import Defaults
import SwiftUI

struct HeaderView: View {
  @State private var appState = AppState.shared

  let controller: SlideoutController
  @FocusState.Binding var searchFocused: Bool

  var previewPlacement: SlideoutPlacement {
    return controller.placement
  }

  private var favoritesHelp: LocalizedStringKey {
    appState.history.showsFavoritesOnly ? "Show Clipboard History" : "Show Favorites"
  }

  var body: some View {
    HStack(spacing: 0) {
      ListHeaderView(
        searchFocused: $searchFocused,
        searchQuery: $appState.history.searchQuery
      )
      .padding(.horizontal, Popup.horizontalPadding)
      .opacity(appState.searchVisible ? 1 : 0)
      .accessibilityHidden(!appState.searchVisible)

      ToolbarButton {
        appState.toggleFavoritesOnly()
        searchFocused = true
      } label: {
        Image(systemName: appState.history.showsFavoritesOnly ? "star.fill" : "star")
          .foregroundStyle(.primary)
      }
      .help(Text(favoritesHelp))
      .accessibilityLabel(Text(favoritesHelp))
      .accessibilityIdentifier("show-favorites")
      .padding(.trailing, Popup.horizontalPadding * 2)

      if appState.searchVisible {
        ToolbarButton {
          controller.togglePreview()
        } label: {
          Image(
            systemName: previewPlacement == .right
              ? "sidebar.left" : "sidebar.right"
          )
        }
        .shortcutKeyHelp(
          name: .togglePreview,
          key: controller.state.isOpen ? "ClosePreview" : "OpenPreview",
          tableName: "PreviewItemView",
          replacementKey: "previewKey"
        )
        .padding(.trailing, Popup.horizontalPadding)
      }
    }
    .layoutPriority(1)
    .padding(.top, Popup.verticalPadding)
    .padding(.horizontal, 10)
    .animation(.default.speed(3), value: appState.navigator.leadSelection)
    .background(.clear)
    .readHeight(appState, into: \.popup.headerHeight)
  }
}
