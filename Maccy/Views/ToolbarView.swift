import Defaults
import KeyboardShortcuts
import SwiftUI

private struct KeyboardShortcutHelpModifier: ViewModifier {
  // A nil name produces help text without a keyboard shortcut substitution.
  let name: KeyboardShortcuts.Name?
  let key: String
  let tableName: String
  let comment: String = ""
  let replacementKey: String

  // Use the same localized description for visual help and the accessibility label.
  private var resolvedText: Text? {
    let localized = NSLocalizedString(key, tableName: tableName, comment: comment)
    guard let name else {
      return Text(localized)
    }
    guard let shortcut = KeyboardShortcuts.Shortcut(name: name) else {
      return nil
    }
    return Text(localized.replacingOccurrences(of: "{\(replacementKey)}", with: shortcut.description))
  }

  func body(content: Content) -> some View {
    if let resolvedText {
      content
        .help(resolvedText)
        .accessibilityLabel(resolvedText)
    } else {
      content
    }
  }
}

struct ToolbarButton<Label: View>: View {
  let action: @MainActor () -> Void
  let label: () -> Label

  var body: some View {
    Button(action: action) {
      label()
    }
    .buttonStyle(.plain)
    .frame(height: 23)
    .excludeFromWindowMovableByBackground()
  }

}

extension View {
  func shortcutKeyHelp(
    name: KeyboardShortcuts.Name? = nil,
    key: String,
    tableName: String,
    replacementKey: String = ""
  ) -> some View {
    self.modifier(
      KeyboardShortcutHelpModifier(
        name: name,
        key: key,
        tableName: tableName,
        replacementKey: replacementKey
      )
    )
  }
}

private struct PreviewToolbarButton: View {
  let symbol: String
  var isOn = false
  let action: @MainActor () -> Void

  @State private var isHovered = false

  var body: some View {
    Button(action: action) {
      Image(systemName: symbol)
        .symbolVariant(isOn ? .fill : .none)
        .font(.system(size: 14, weight: .medium))
        .frame(width: 26, height: 26)
        .contentShape(.rect(cornerRadius: 6))
    }
    .buttonStyle(PreviewToolbarButtonStyle(isHovered: isHovered))
    .onHover { isHovered = $0 }
    .accessibilityAddTraits(isOn ? .isSelected : [])
    .excludeFromWindowMovableByBackground()
  }
}

private struct PreviewToolbarButtonStyle: ButtonStyle {
  let isHovered: Bool

  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(.primary)
      .background(
        Color.primary.opacity(backgroundOpacity(isPressed: configuration.isPressed)),
        in: .rect(cornerRadius: 6)
      )
      .opacity(isEnabled ? 1 : 0.4)
  }

  private func backgroundOpacity(isPressed: Bool) -> Double {
    guard isEnabled else { return 0 }
    if isPressed { return 0.22 }
    if isHovered { return 0.14 }
    return 0
  }
}

struct ToolbarView: View {
  @State private var appState = AppState.shared
  @State private var editingItem: HistoryItemDecorator?

  @Namespace var unionNamespace

  enum Section: Hashable {
    case itemOptions
  }

  private var shouldUnpin: Bool {
    return appState.navigator.selection.items.allSatisfy { $0.isPinned }
  }

  private var pinActionDisabled: Bool {
    return appState.navigator.selection.items.contains { $0.isPinned }
      && appState.navigator.selection.items.contains { !$0.isPinned }
  }

  private var selectedImageItem: HistoryItemDecorator? {
    guard appState.navigator.selection.count == 1,
          let item = appState.navigator.selection.first,
          item.hasImage else {
      return nil
    }

    return item
  }

  private var selectedImageText: String? {
    guard let item = selectedImageItem else {
      return nil
    }

    let text = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : item.title
  }

  private var editItemEnabled: Bool {
    guard appState.navigator.selection.count == 1 else { return false }
    guard let item = appState.navigator.selection.first else { return false }
    return item.hasPlainText || item.hasRichText || item.hasImage
  }

  private var editableItem: HistoryItemDecorator? {
    guard editItemEnabled else { return nil }
    return appState.navigator.selection.first
  }

  var body: some View {
    HStack(spacing: 6) {
      Spacer(minLength: 0)

      if !appState.navigator.selection.isEmpty {
        if selectedImageItem != nil {
          PreviewToolbarButton(symbol: "text.viewfinder") {
            guard let selectedImageText else { return }
            Clipboard.shared.copyInMaccy(selectedImageText)
          }
          .accessibilityIdentifier("copy-extracted-text")
          .shortcutKeyHelp(key: "CopyExtractedText", tableName: "PreviewItemView")
          .disabled(selectedImageText == nil)
        }

        if appState.navigator.selection.count == 1, let item = appState.navigator.selection.first {
          favoriteButton(for: item)
        }

        PreviewToolbarButton(symbol: "pin", isOn: shouldUnpin) {
          withAnimation {
            appState.togglePin()
          }
        }
        .accessibilityLabel(Text(shouldUnpin ? "history_item_unpin_action" : "history_item_pin_action"))
        .accessibilityIdentifier("toggle-pin")
        .shortcutKeyHelp(
          name: .pin,
          key: shouldUnpin ? "UnpinKey" : "PinKey",
          tableName: "PreviewItemView",
          replacementKey: "pinKey"
        )
        .disabled(pinActionDisabled)

        PreviewToolbarButton(symbol: "pencil.and.list.clipboard") {
          appState.isEditingContent = true
          editingItem = editableItem
        }
        .shortcutKeyHelp(key: "EditItem", tableName: "PreviewItemView")
        .disabled(!editItemEnabled)
        .accessibilityIdentifier("edit-item")

        PreviewToolbarButton(symbol: "trash") {
          appState.deleteSelection()
        }
        .accessibilityIdentifier("delete-item")
        .shortcutKeyHelp(
          name: .delete,
          key: "DeleteKey",
          tableName: "PreviewItemView",
          replacementKey: "deleteKey"
        )
      }

      if appState.navigator.pasteStackSelected {
        PreviewToolbarButton(symbol: "stop") {
          appState.removePasteStack()
        }
        .accessibilityLabel(Text("toolbar_remove_paste_stack_action"))
      }
    }
    .disabled(appState.preview.state != .open)
    .sheet(item: $editingItem, onDismiss: {
      finishEditingPinnedItem()
    }) { item in
      ItemEditorView(for: item)
    }
  }

  private func favoriteButton(for item: HistoryItemDecorator) -> some View {
    let label: LocalizedStringKey = item.isFavorite ? "Edit Favorite" : "Add to Favorites"

    return PreviewToolbarButton(symbol: "star", isOn: item.isFavorite) {
      appState.editFavorite()
    }
    .help(Text(label))
    .accessibilityLabel(Text(label))
    .accessibilityIdentifier("edit-favorite")
    .popover(item: $appState.favoriteNoteItem, arrowEdge: .top) { favorite in
      FavoriteEditorView(for: favorite, history: appState.history)
    }
  }

  private func finishEditingPinnedItem() {
    editingItem = nil
    appState.isEditingContent = false
  }
}
