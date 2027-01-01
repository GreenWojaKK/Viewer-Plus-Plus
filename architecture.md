# Viewer++

## Window

The process that owns the window creates one `AppController`. On Windows, a later launch can hand its paths to the listening instance. The receiving window decides when to come to the front. A file passed at startup and a path returned by Open File enter the same viewer.

The controller owns the toolbar, dialogs, keyboard focus, usage monitor and subscriptions. It places a TPUI `Explorer` and one `Viewer` in the window. The viewer draws its own tab bar. The controller places the optional side panel and adds usage to the status bar.

## Selection

Open Folder changes the tree root. Opening a file selects a tab in the existing viewer. An explorer request preserves the document kind or SQLite table. The viewer reports the active path and table so the tree can follow selection. Closing the last tab leaves the explorer and window available.

The component that completes a move to the trash emits `Trashed`. The controller closes matching tabs for moves from the tree and refreshes the tree for moves from the viewer. Cancelling the prompt leaves both intact.

## Background work

The controller supplies the app directory as `ViewerOptions::state_dir`. Polling checks the query inbox and the active document. Usage sampling includes the viewer's helpers. The window holds the subscriptions and records the final reading on release. [TPUI](https://github.com/GreenWojaKK/TPUI/blob/main/architecture.md) owns file sessions, document versions and helper processes.
