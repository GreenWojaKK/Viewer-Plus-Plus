#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod app;
mod open_requests;

use gpui::{
    App, Bounds, KeyBinding, TitlebarOptions, WindowBounds, WindowOptions, prelude::*, px, size,
};
use gpui_platform::application;
use viewer::ui::explorer::RefreshExplorer;
use viewer::{CloseAllTabs, CloseTab, Find, FindNext, FindPrevious, NextTab, PreviousTab};

use crate::app::{AppController, OpenFile};

fn main() {
    let open_requests = match open_requests::begin() {
        open_requests::Startup::Run(requests) => requests,
        open_requests::Startup::HandedOver => return,
    };
    application().run(move |cx: &mut App| {
        cx.bind_keys([
            KeyBinding::new("ctrl-o", OpenFile, None),
            KeyBinding::new("ctrl-tab", NextTab, None),
            KeyBinding::new("ctrl-shift-tab", PreviousTab, None),
            KeyBinding::new("ctrl-w", CloseTab, None),
            KeyBinding::new("ctrl-shift-w", CloseAllTabs, None),
            KeyBinding::new("ctrl-f", Find, None),
            KeyBinding::new("f3", FindNext, None),
            KeyBinding::new("shift-f3", FindPrevious, None),
            KeyBinding::new("f5", RefreshExplorer, None),
        ]);
        cx.bind_keys(viewer::key_bindings());

        // Single-window app: quit when the window closes.
        cx.on_window_closed(|cx, _| {
            if cx.windows().is_empty() {
                cx.quit();
            }
        })
        .detach();

        let bounds = Bounds::centered(None, size(px(1280.), px(800.)), cx);
        cx.open_window(
            WindowOptions {
                window_bounds: Some(WindowBounds::Windowed(bounds)),
                // On Windows the app draws the title bar, merged with its toolbar.
                titlebar: Some(TitlebarOptions {
                    title: Some("Viewer++".into()),
                    appears_transparent: cfg!(target_os = "windows"),
                    ..Default::default()
                }),
                ..Default::default()
            },
            |window, cx| cx.new(|cx| AppController::new(open_requests, window, cx)),
        )
        .expect("cannot open the main window");
        cx.activate(true);
    });
}
