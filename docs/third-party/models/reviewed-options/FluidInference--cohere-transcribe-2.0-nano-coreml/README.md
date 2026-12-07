---
license: apache-2.0
base_model: CohereLabs/cohere-transcribe-2.0-nano
pipeline_tag: automatic-speech-recognition
library_name: coreml
language:
- ar
- de
- el
- en
- es
- fr
- it
- ja
- ko
- nl
- pl
- pt
- vi
- zh
tags:
- coreml
- speech-recognition
- fluidaudio
- cohere
---

# Cohere Transcribe 2.0 Nano · Core ML

[Cohere Transcribe 2.0 Nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano) (450M parameters,
Apache-2.0, released 2026-12-07) converted to Core ML for [FluidAudio](https://github.com/FluidInference/FluidAudio).
14 languages (ar, de, el, en, es, fr, it, ja, ko, nl, pl, pt, vi, zh), language detection, verbatim or clean
transcripts, 35 s windows.

Weights are Cohere's, unchanged except for precision. Use through FluidAudio's `CoherePipeline` with
`model: .transcribe2Nano`, or load the models directly with the contract below.

## Files

| Path | What | Size | Minimum OS |
|---|---|---:|---|
| `q8/cohere_encoder.mlmodelc` | FastConformer encoder + projector, INT8 per-channel weights, FP16 activations | 345 MB | iOS 17 / macOS 14 |
| `q8/cohere_decoder_cache_external_v3.mlmodelc` | 4-layer GQA decoder step, FP16, static 256-slot KV cache | 160 MB | iOS 17 / macOS 14 |
| `f16/cohere_encoder.mlmodelc` | the encoder in FP16 | 685 MB | iOS 17 / macOS 14 |
| `f16/cohere_decoder_cache_external_v3.mlmodelc` | the same decoder | 160 MB | |
| `q8/vocab.json`, `f16/vocab.json` | id → SentencePiece piece (16,384 entries, byte fallback as `<0xNN>`) | | |

`.mlpackage` sources sit next to each `.mlmodelc`. The file names match the
[cohere-transcribe-03-2026-coreml](https://huggingface.co/FluidInference/cohere-transcribe-03-2026-coreml) repo so one
host loads both checkpoints.

## Contract

**Encoder** `cohere_encoder`

| | shape | dtype | |
|---|---|---|---|
| in `input_features` | `[1, 128, 3500]` | fp32 | log-mel (128 bins, 25 ms window, 10 ms hop, preemphasis 0.97, per-feature mean/var normalised over the valid frames), mel-major, zero padded to 35 s |
| in `feature_length` | `[1]` | int32 | valid mel frames |
| out `hidden_states` | `[1, 438, 1024]` | fp16 | encoder output projected to the decoder width; valid frames = `floor((n-1)/2)+1` applied three times to `feature_length` |

**Decoder step** `cohere_decoder_cache_external_v3`

| | shape | dtype | |
|---|---|---|---|
| in `input_id` | `[1, 1]` | int32 | current token |
| in `position_id` | `[1, 1]` | int32 | decode step (RoPE position and cache slot) |
| in `encoder_hidden_states` | `[1, 438, 1024]` | fp16 | encoder output |
| in `cross_attention_mask` | `[1, 1, 1, 438]` | fp16 | additive: 0 on valid frames, -1e4 past them |
| in `attention_mask` | `[1, 1, 1, 256]` | fp16 | additive: 0 on slots `0...step`, -1e4 after |
| in `k_cache_{0..3}`, `v_cache_{0..3}` | `[1, 4, 256, 128]` | fp16 | KV cache, zeros at step 0 |
| out `logits` | `[1, 16384]` | fp32 | |
| out `k_cache_{i}_out`, `v_cache_{i}_out` | `[1, 4, 256, 128]` | fp16 | cache with slot `step` written |

Prompt (fed one token per step, the last prompt step yields the first output):
`▁ <|startofcontext|> <|startoftranscript|> <|pnc|> <|verbatim|>|<|clean|> <|xx|>|<|unklang|>` =
`[13764, 7, 4, 5, 221|222, lang|21]`, language ids `ar 28, de 76, el 77, en 62, es 169, fr 69, it 97, ja 98, ko 110,
nl 60, pl 148, pt 149, vi 194, zh 50`. Greedy decode until `<|endoftext|>` (3). The prompt and the output share the
256 slots, so one 35 s window yields at most 251 tokens.

## How it was converted

`transformers` 5.27.0 (`cohere_asr_v2`), `coremltools` 9.0, `torch` 2.15. The graphs are the upstream modules with
three export-time changes that keep fp16 exact: every RMSNorm scales by `max|x|` before squaring and normalises with
the sum of squares (the residual stream reaches |x| ≈ 850 in the encoder and ≈ 920 in the decoder, past fp16's square
range), the decoder gathers RoPE cos/sin from fp32 tables indexed by `position_id`, and the encoder's attention is
re-expressed with static shapes. INT8 is
coremltools `linear_quantize_weights` (per-channel symmetric). Conversion code:
[model-lab/models/cohere-transcribe-2.0-coreml](https://github.com/Alex-Wengg/model-lab/tree/main/models/cohere-transcribe-2.0-coreml).

## Parity

Against `transformers` 5.27.0 fp32 greedy decoding on the 28 FLEURS test clips in the upstream repo's `tests/`
(two per language, language given), token-identical outputs:

| Encoder | Compute units | Token-identical clips |
|---|---|---:|
| f16 | CPU + Neural Engine | 26 / 28 |
| q8 | CPU + Neural Engine | 26 / 28 |
| q8 | all (GPU encoder) | 26 / 28 |

Both miss a trailing period on one English clip; f16 also writes `τον` for `το` once in a 177-token Greek clip, and q8
instead ends one French clip two words early. The Swift CLI, with FluidAudio's own mel front-end, reproduces the Python
Core ML harness clip for clip.

## Speed

M5 Pro, macOS 27, Python Core ML harness: encoder 41 ms per 35 s window on the Neural Engine (q8), 141 ms on the
GPU; decoder 3.1 ms per token. FluidAudio release CLI, whole `transcribeLong` call including the mel front-end:
a 23.7 s clip in 0.37 s (64x real time), 147 s of English in 1.72 s (85x), 107 s of Japanese in 1.64 s (65x);
process footprint ~40–50 MB after three calls.

## Changelog

| Date | Files | Change | Issue | Code | FluidAudio PR | HF commit |
|---|---|---|---|---|---|---|
| 2026-12-07 | `q8/`, `f16/` | first export of Cohere Transcribe 2.0 Nano | [FluidAudio #49](https://github.com/FluidInference/FluidAudio/issues/49#issuecomment-7488092745) | [model-lab](https://github.com/Alex-Wengg/model-lab/tree/main/models/cohere-transcribe-2.0-coreml) | [FluidAudio #1234](https://github.com/FluidInference/FluidAudio/pull/1234) | [`dc066bf4`](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml/commit/dc066bf4cafdb54044d0584666a125deb5859087) (q8), [`1d33d98a`](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml/commit/1d33d98ac3369b9feef899f28b9a988f33d050f9) (f16) |
