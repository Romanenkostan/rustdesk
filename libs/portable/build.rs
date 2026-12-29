// Modified by Intruvis Systems Inc. on 2026-12-28. See NOTICE.md.
fn main() -> Result<(), Box<dyn std::error::Error>> {
    #[cfg(windows)]
    {
        use std::io::Write;
        let mut res = winres::WindowsResource::new();
        let version = include_str!("../../flutter/pubspec.yaml")
            .lines()
            .find_map(|line| line.strip_prefix("version: "))
            .ok_or("Missing Flutter version")?
            .trim()
            .replace('+', ".");
        let mut number = 0u64;
        for part in version.split('.') {
            number = (number << 16) | u64::from(part.parse::<u16>()?);
        }
        res.set("FileVersion", &version)
            .set("ProductVersion", &version)
            .set_version_info(winres::VersionInfo::FILEVERSION, number)
            .set_version_info(winres::VersionInfo::PRODUCTVERSION, number)
            .set_icon("../../res/icon.ico")
            .set_language(winapi::um::winnt::MAKELANGID(
                winapi::um::winnt::LANG_ENGLISH,
                winapi::um::winnt::SUBLANG_ENGLISH_US,
            ))
            .set_manifest_file("../../res/manifest.xml");
        match res.compile() {
            Err(e) => {
                write!(std::io::stderr(), "{}", e).unwrap();
                std::process::exit(1);
            }
            Ok(_) => {}
        }
    }
    Ok(())
}
