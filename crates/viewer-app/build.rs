//! Embeds the icon and the version information, whose description Windows shows as the app's name, in the viewer's
//! executable.

fn main() {
    println!("cargo:rerun-if-changed=app.rc");
    println!("cargo:rerun-if-changed=assets/app.ico");
    embed_resource::compile_for("app.rc", ["viewer-app"], embed_resource::NONE)
        .manifest_required()
        .expect("compile the icon and version resource");
}
