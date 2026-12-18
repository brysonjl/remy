//
//  SidebarView.swift
//  Dictate Anywhere
//
//  Custom navigation sidebar (design-system organism).
//

import SwiftUI

struct SidebarView: View {
    @Environment(AppState.self) private var appState
    @Binding var selectedPage: SidebarPage

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            DSBrand()
                .padding(.horizontal, 6)
                .padding(.bottom, 16)

            ForEach(visiblePages.filter { !$0.isAdvanced }) { navItem($0) }

            Text("ADVANCED")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1.3)
                .foregroundStyle(DS.Colors.textSecondary)
                .padding(.horizontal, 10)
                .padding(.top, 14)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)

            ForEach(visiblePages.filter(\.isAdvanced)) { navItem($0) }

            Spacer(minLength: 0)

            DSFooterCard(
                statusText: appState.serviceStatus.text,
                statusColor: appState.serviceStatus.color,
                versionText: "Version \(appVersion)"
            )
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 14)
        .frame(width: DS.Metrics.sidebarWidth, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(DS.Colors.bgSidebar)
        .modifier(SidebarWindowDragModifier())
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(DS.Colors.border)
                .frame(width: 1)
        }
    }

    private func navItem(_ page: SidebarPage) -> some View {
        DSNavItem(
            title: page.title,
            systemImage: page.icon,
            isSelected: selectedPage == page
        ) {
            selectedPage = page
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    private var visiblePages: [SidebarPage] {
        SidebarPage.allCases.filter { $0.isVisible(for: appState.settings.engineChoice) }
    }
}
