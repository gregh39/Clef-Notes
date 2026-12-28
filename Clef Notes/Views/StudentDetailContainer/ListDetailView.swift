import SwiftUI
import CoreData

/// A list that pushes the chosen item, or shows it beside the list where there's room (the
/// open iPhone Duo, iPad).
///
/// The navigation stack is the same one in both layouts. When it's wide enough, a second copy
/// of the list appears beside it and covers for the one at the stack's root. Folding the
/// phone therefore moves nothing, and open sheets keep their typed text.
/// `NavigationSplitView` can't be used here: it closes and reopens the item's sheets when it
/// collapses, which loses unsaved text.
@available(iOS 26.0, *)
struct ListDetailView<Item: NSManagedObject, ListContent: View, DetailContent: View>: View {
    @Binding var path: [Item]
    let placeholder: LocalizedStringKey
    let placeholderImage: String
    /// Builds the list. In the side column it gets a selection to set; in the stack it gets
    /// nil, and its rows push.
    /// Present its sheets from outside this view. Folding swaps the two copies, and a sheet
    /// that one of them presents would start over.
    @ViewBuilder let list: (Binding<Item?>?) -> ListContent
    @ViewBuilder let detail: (Item) -> DetailContent

    @Environment(\.managedObjectContext) private var viewContext
    @State private var width: CGFloat = 0
    /// Once created, the column stays (hidden) when the phone folds, so it keeps its place.
    /// It's never created where there's no room for it.
    @State private var hasColumn = false

    private var isWide: Bool { width >= 700 }
    private var columnWidth: CGFloat { min(max(width * 0.4, 320), 400) }

    /// The open item. Choosing another replaces it, rather than pushing on top of it.
    private var selection: Binding<Item?> {
        Binding(
            get: { path.first },
            set: { item in
                guard let item, path != [item] else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { path = [item] }
            }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            if hasColumn {
                NavigationStack {
                    list(selection)
                        // On the Duo every navigation stack keeps clear of the strip of
                        // controls on the trailing edge, but it's beside the item, not here.
                        .ignoresSafeArea(.container, edges: .trailing)
                }
                    .frame(width: isWide ? columnWidth : 0)
                    .opacity(isWide ? 1 : 0)
                    .allowsHitTesting(isWide)
                    .accessibilityHidden(!isWide)
                Divider()
                    .ignoresSafeArea()
                    .frame(width: isWide ? nil : 0)
                    .opacity(isWide ? 1 : 0)
            }
            stack
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
            width = newWidth
            if isWide { hasColumn = true }
        }
        // The column stays on screen when its item is deleted, so the item has to be put away.
        // Only the view context: iCloud's own contexts post this from background threads.
        .onReceive(NotificationCenter.default.publisher(for: .NSManagedObjectContextObjectsDidChange, object: viewContext)) { note in
            guard !path.isEmpty,
                  let deleted = note.userInfo?[NSDeletedObjectsKey] as? Set<NSManagedObject>,
                  path.contains(where: { deleted.contains($0) }) else { return }
            path = []
        }
    }

    private var stack: some View {
        NavigationStack(path: $path) {
            list(nil)
                // Hidden, not removed, so the stack keeps its root.
                .opacity(isWide ? 0 : 1)
                .allowsHitTesting(!isWide)
                .accessibilityHidden(isWide)
                .toolbarVisibility(isWide ? .hidden : .automatic, for: .navigationBar)
                .overlay {
                    if isWide {
                        ContentUnavailableView(placeholder, systemImage: placeholderImage)
                            .background(Color(.systemGroupedBackground), ignoresSafeAreaEdges: .all)
                    }
                }
                .navigationDestination(for: Item.self) { item in
                    detail(item)
                        // A new identity per item, so nothing carries over from the last one.
                        .id(ObjectIdentifier(item))
                        .navigationBarBackButtonHidden(isWide)
                }
        }
    }
}

/// A row in `ListDetailView`'s side column. It shows the item, and is highlighted while it's
/// open. (`List(selection:)` paints the row in the accent color on iPad, which hides the
/// colored details on the cards.)
struct SelectableRow<Item: NSManagedObject, Label: View>: View {
    let item: Item
    @Binding var selection: Item?
    @ViewBuilder let label: () -> Label

    private var isSelected: Bool { selection == item }

    var body: some View {
        Button {
            selection = item
        } label: {
            label()
                .contentShape(Rectangle())   // ensures full row is tappable
        }
        .buttonStyle(.plain)
        .listRowBackground(Color(isSelected ? .systemGray4 : .secondarySystemGroupedBackground))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
