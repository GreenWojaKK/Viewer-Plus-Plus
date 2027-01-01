//! Windows reads the app name, version and icon from the executable.

fn main() {
    println!("cargo:rerun-if-changed=app.rc");
    println!("cargo:rerun-if-changed=assets/app.ico");
    let version = env!("CARGO_PKG_VERSION");
    let macros = [
        format!("VERSION_TEXT=\"{version}\""),
        format!(
            "VERSION_NUMBERS={},{},{},0",
            env!("CARGO_PKG_VERSION_MAJOR"),
            env!("CARGO_PKG_VERSION_MINOR"),
            env!("CARGO_PKG_VERSION_PATCH")
        ),
    ];
    embed_resource::compile_for("app.rc", ["viewer-app"], macros)
        .manifest_required()
        .expect("compile the icon and version resource");
}
