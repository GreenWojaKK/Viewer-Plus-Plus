use std::path::PathBuf;
use std::time::{Duration, Instant};

use gpui::{
    ClickEvent, Context, Div, Entity, FocusHandle, PathPromptOptions, Pixels, Stateful, Window,
    actions, div, prelude::*, px,
};
use tpui::refresh::{Refresh, refresh_button};
use tpui::table::text_tooltip;
use tpui::theme;
use tpui::usage::{Measured, Reading, UsageMonitor};
use viewer::ui::explorer::{ExplorerEvent, ExplorerView, RefreshExplorer};
use viewer::ui::panel::panel_with;
use viewer::usage_log::{UsageEvent, file_context};
use viewer::{
    CloseAllTabs, CloseFind, CloseTab, Find, FindNext, FindPrevious, NextTab, PreviousTab, Viewer,
    ViewerEvent, ViewerOptions,
};

use crate::open_requests::OpenRequest;

actions!(viewer_app, [OpenFile, OpenFolder]);

const TOOLBAR_HEIGHT: Pixels = px(36.);
const EXPLORER_WIDTH: Pixels = px(240.);
/// How often the message file, the open document's file and the usage log's schedule are checked.
const POLL_INTERVAL: Duration = Duration::from_millis(500);

/// Root view of the window: the toolbar, the explorer, the viewer with its side panel, and the status bar with the usage
/// reading. Opens what the explorer, the file dialogs and other launches of the app ask for.
pub struct AppController {
    focus_handle: FocusHandle,
    viewer: Entity<Viewer>,
    explorer: Entity<ExplorerView>,
    usage: UsageMonitor,
    /// The last reading the user asked for, shown in the status bar. `None` when the system gave none.
    usage_reading: Refresh<Option<Measured>>,
    _subscriptions: Vec<gpui::Subscription>,
}

impl AppController {
    pub fn new(
        open_requests: async_channel::Receiver<OpenRequest>,
        window: &mut Window,
        cx: &mut Context<Self>,
    ) -> Self {
        let focus_handle = cx.focus_handle();
        focus_handle.focus(window, cx);

        theme::follow_appearance(window.appearance());
        let appearance_events = cx.observe_window_appearance(window, |_, window, cx| {
            if theme::follow_appearance(window.appearance()) {
                window.refresh();
                cx.notify();
            }
        });

        let app_dir = tpui::storage::app_dir("Viewer++");
        let options = ViewerOptions {
            state_dir: app_dir.clone(),
            tab_bar: true,
        };
        let viewer = cx.new(|cx| Viewer::new(options, window, cx));
        let viewer_events = cx.subscribe(&viewer, |this, _, event: &ViewerEvent, cx| match event {
            ViewerEvent::Usage(event) => this.record_usage_soon(*event, cx),
            ViewerEvent::Activated { path, table } => this.explorer.update(cx, |explorer, cx| {
                explorer.file_activated(path, table.as_deref(), cx)
            }),
            ViewerEvent::Trashed(_) => this.explorer.update(cx, |explorer, cx| explorer.reread(cx)),
        });
        // The side panel and the status bar show the viewer's state.
        let viewer_changes = cx.observe(&viewer, |_, _, cx| cx.notify());

        // Opening a file from the explorer uses the same path as Open File.
        let explorer = cx.new(ExplorerView::new);
        let explorer_events =
            cx.subscribe(
                &explorer,
                |this, _, event: &ExplorerEvent, cx| match event {
                    ExplorerEvent::Open(source) => this
                        .viewer
                        .update(cx, |viewer, cx| viewer.open_source(source.clone(), cx)),
                    ExplorerEvent::OpenDocument(path, kind) => {
                        this.viewer.update(cx, |viewer, cx| {
                            viewer.open_document(path.clone(), *kind, cx)
                        })
                    }
                    // Viewer++ keeps no pinned files, so its explorer offers no Pin.
                    ExplorerEvent::Pin(_) => {}
                    ExplorerEvent::Trashed(path) => this
                        .viewer
                        .update(cx, |viewer, cx| viewer.close_path(path, cx)),
                },
            );

        let mut usage = UsageMonitor::new(app_dir.map(|dir| dir.join("usage-log")));
        if let Some(reading) = Reading::of_app("viewer") {
            usage.record(UsageEvent::Start.as_str(), file_context(None), reading);
        }
        // Closing the window releases this view on the way to quitting.
        cx.on_release(|this, cx| {
            this.record_usage(UsageEvent::Exit, cx);
        })
        .detach();
        cx.spawn_in(window, async move |this, cx| {
            loop {
                cx.background_executor().timer(POLL_INTERVAL).await;
                if this
                    .update_in(cx, |this, window, cx| {
                        this.viewer.update(cx, |viewer, cx| viewer.poll(window, cx));
                        if this.usage.tick_due(Instant::now()) {
                            this.record_usage(UsageEvent::Tick, cx);
                        }
                    })
                    .is_err()
                {
                    break;
                }
            }
        })
        .detach();

        cx.spawn_in(window, async move |this, cx| {
            while let Ok(request) = open_requests.recv().await {
                if this
                    .update_in(cx, |this, window, cx| {
                        this.viewer
                            .update(cx, |viewer, cx| viewer.open_path(request.path, cx));
                        if request.bring_forward {
                            window.activate_window();
                        }
                    })
                    .is_err()
                {
                    break;
                }
            }
        })
        .detach();

        Self {
            focus_handle,
            viewer,
            explorer,
            usage,
            usage_reading: Refresh::new(),
            _subscriptions: vec![
                appearance_events,
                viewer_events,
                viewer_changes,
                explorer_events,
            ],
        }
    }

    fn open_file(&mut self, _: &OpenFile, _window: &mut Window, cx: &mut Context<Self>) {
        self.prompt_for_path(
            false,
            |this, path, cx| {
                this.viewer
                    .update(cx, |viewer, cx| viewer.open_path(path, cx))
            },
            cx,
        );
    }

    fn open_folder(&mut self, _: &OpenFolder, _window: &mut Window, cx: &mut Context<Self>) {
        self.prompt_for_path(
            true,
            |this, path, cx| {
                this.explorer
                    .update(cx, |explorer, cx| explorer.set_root(path, cx))
            },
            cx,
        );
    }

    /// Picks one file or folder with the native dialog. Cancelling keeps the current state.
    fn prompt_for_path(
        &mut self,
        directories: bool,
        on_pick: impl FnOnce(&mut Self, PathBuf, &mut Context<Self>) + 'static,
        cx: &mut Context<Self>,
    ) {
        let selection = cx.prompt_for_paths(PathPromptOptions {
            files: !directories,
            directories,
            multiple: false,
            prompt: None,
        });
        cx.spawn(async move |this, cx| {
            let result = selection.await;
            this.update(cx, |this, cx| match result {
                Ok(Ok(Some(paths))) => {
                    if let Some(path) = paths.into_iter().next() {
                        this.viewer
                            .update(cx, |viewer, cx| viewer.set_error(None, cx));
                        on_pick(this, path, cx);
                    }
                }
                Ok(Ok(None)) | Err(_) => {}
                Ok(Err(err)) => {
                    let error = format!("Cannot open the dialog: {err:#}").into();
                    this.viewer
                        .update(cx, |viewer, cx| viewer.set_error(Some(error), cx));
                }
            })
            .ok();
        })
        .detach();
    }

    fn record_usage(&mut self, event: UsageEvent, cx: &gpui::App) -> Option<Measured> {
        let viewer = self.viewer.read(cx);
        let file = viewer.active_file(cx);
        let reading = viewer.add_worker_usage(Reading::of_app("viewer")?, cx);
        Some(
            self.usage
                .record(event.as_str(), file_context(file.as_ref()), reading),
        )
    }

    /// Records usage once this update has finished, so that what it dropped is gone from the reading.
    fn record_usage_soon(&mut self, event: UsageEvent, cx: &mut Context<Self>) {
        let this = cx.entity().downgrade();
        cx.defer(move |cx| {
            this.update(cx, |this, cx| {
                this.record_usage(event, cx);
            })
            .ok();
        });
    }

    /// Takes the reading the user asked for and shows it.
    fn take_usage_snapshot(&mut self, cx: &mut Context<Self>) {
        let ticket = self.usage_reading.begin();
        let measured = self.record_usage(UsageEvent::Snapshot, cx);
        self.usage_reading.finish(ticket, measured);
        cx.notify();
    }

    /// The top bar: the app's name and buttons, the active file's title, and the theme switch. On Windows it is also the
    /// window's title bar, which drags the window and ends with the window's buttons.
    fn render_toolbar(&self, window: &Window, cx: &mut Context<Self>) -> impl IntoElement {
        let title = self.viewer.read(cx).active_title();
        let custom_title_bar = cfg!(target_os = "windows");
        let bar = if custom_title_bar {
            tpui::title_bar::title_bar(TOOLBAR_HEIGHT)
        } else {
            div()
                .flex_none()
                .h(TOOLBAR_HEIGHT)
                .flex()
                .items_center()
                .bg(theme::surface())
        };
        let controls = custom_title_bar.then(|| tpui::title_bar::window_controls(window));
        bar.pl_2()
            .gap_1()
            .border_b_1()
            .border_color(theme::border())
            .child(
                div()
                    .flex_none()
                    .px_2()
                    .text_color(theme::text_muted())
                    .child("Viewer++"),
            )
            .child(
                toolbar_button("open-file", "Open File").on_click(cx.listener(
                    |this, _: &ClickEvent, window, cx| this.open_file(&OpenFile, window, cx),
                )),
            )
            .child(
                toolbar_button("open-folder", "Open Folder").on_click(cx.listener(
                    |this, _: &ClickEvent, window, cx| this.open_folder(&OpenFolder, window, cx),
                )),
            )
            .child(toolbar_button("query", "Query").on_click(cx.listener(
                |this, event: &ClickEvent, window, cx| {
                    let position = event.position();
                    this.viewer.update(cx, |viewer, cx| {
                        viewer.open_query_menu(position, window, cx)
                    });
                },
            )))
            .child(div().flex_1())
            .child(
                div()
                    .min_w_0()
                    .truncate()
                    .text_color(theme::text_muted())
                    .child(title),
            )
            .child(div().flex_1())
            .child(
                toolbar_button("theme-mode", theme::toggle_mode_label())
                    .flex_none()
                    .on_click(cx.listener(|_, _: &ClickEvent, window, cx| {
                        theme::toggle_mode();
                        window.refresh();
                        cx.notify();
                    })),
            )
            .children(controls)
    }

    fn render_status_bar(&self, cx: &mut Context<Self>) -> Div {
        self.viewer.read(cx).status_bar(cx).child(
            refresh_button(
                "usage-snapshot",
                self.usage_reading.label("Usage", |measured| {
                    measured
                        .as_ref()
                        .map_or("Usage unavailable".to_string(), Measured::summary)
                }),
            )
            .ml_auto()
            .on_click(cx.listener(|this, _, _, cx| this.take_usage_snapshot(cx))),
        )
    }
}

/// Forwards an action to the viewer, which takes the tab and find actions also while the focus is outside it.
macro_rules! forward {
    ($cx:expr, $action:ty, $method:ident) => {
        $cx.listener(|this: &mut AppController, action: &$action, window, cx| {
            this.viewer
                .update(cx, |viewer, cx| viewer.$method(action, window, cx))
        })
    };
}

impl Render for AppController {
    fn render(&mut self, window: &mut Window, cx: &mut Context<Self>) -> impl IntoElement {
        let explorer = self.explorer.read(cx);
        let explorer_refresh = explorer.has_root().then(|| {
            refresh_button("explorer-refresh", explorer.refresh_label())
                .when_some(explorer.refresh_tooltip(), |button, tooltip| {
                    button.tooltip(text_tooltip(tooltip))
                })
                .on_click(cx.listener(|this, _: &ClickEvent, _, cx| {
                    this.explorer.update(cx, |explorer, cx| explorer.reread(cx))
                }))
                .into_any_element()
        });
        let side_panel = self.viewer.read(cx).side_panel();
        div()
            .track_focus(&self.focus_handle)
            .on_action(cx.listener(Self::open_file))
            .on_action(cx.listener(Self::open_folder))
            .on_action(cx.listener(|this, _: &RefreshExplorer, _, cx| {
                this.explorer.update(cx, |explorer, cx| explorer.reread(cx))
            }))
            .on_action(forward!(cx, NextTab, next_tab))
            .on_action(forward!(cx, PreviousTab, previous_tab))
            .on_action(forward!(cx, CloseTab, close_active_tab))
            .on_action(forward!(cx, CloseAllTabs, close_all_tabs_action))
            .on_action(forward!(cx, Find, open_find))
            .on_action(forward!(cx, CloseFind, close_find_action))
            .on_action(forward!(cx, FindNext, find_next))
            .on_action(forward!(cx, FindPrevious, find_previous))
            .size_full()
            .flex()
            .flex_col()
            .bg(theme::background())
            .font_family(theme::ui_font())
            .text_color(theme::text())
            .text_sm()
            .child(self.render_toolbar(window, cx))
            .child(
                div()
                    .flex_1()
                    .min_h_0()
                    .flex()
                    .child(
                        panel_with("Explorer", explorer_refresh)
                            .flex_none()
                            .w(EXPLORER_WIDTH)
                            .border_r_1()
                            .child(div().flex_1().min_h_0().child(self.explorer.clone())),
                    )
                    .child(self.viewer.clone())
                    .children(side_panel),
            )
            .child(self.render_status_bar(cx))
    }
}

/// A text button of the top bar: no fill until the pointer is over it. It occludes the title bar's drag area, so a press
/// on it is a click.
fn toolbar_button(id: &'static str, label: &'static str) -> Stateful<Div> {
    div()
        .id(id)
        .h(px(26.))
        .px_2()
        .flex()
        .items_center()
        .rounded_sm()
        .occlude()
        .hover(|style| style.bg(theme::hover()))
        .cursor_pointer()
        .child(label)
}
