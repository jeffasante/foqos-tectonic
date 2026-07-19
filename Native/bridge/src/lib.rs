use std::{
    ffi::{c_char, c_void, CStr, CString},
    path::{Path, PathBuf},
    ptr,
};

use tectonic::driver::{OutputFormat, ProcessingSessionBuilder};
use tectonic::status::NoopStatusBackend;

const OK: i32 = 0;
const INVALID_ARGUMENT: i32 = 1;
const COMPILE_ERROR: i32 = 2;
const PANIC: i32 = 3;

#[cfg(target_os = "ios")]
fn configure_fontconfig(working_dir: &Path) -> Result<(), String> {
    let cache_dir = working_dir.join("fontconfig-cache");
    std::fs::create_dir_all(&cache_dir)
        .map_err(|e| format!("failed to create Fontconfig cache: {e}"))?;
    let config_path = working_dir.join("fonts.conf");
    if !config_path.exists() {
        let config = format!(
            "<?xml version=\"1.0\"?><fontconfig><dir>/System/Library/Fonts</dir>\
             <dir>/System/Library/Fonts/Cache</dir>\
             <cachedir>{}</cachedir></fontconfig>",
            cache_dir.to_string_lossy()
        );
        std::fs::write(&config_path, config)
            .map_err(|e| format!("failed to create Fontconfig configuration: {e}"))?;
    }

    // Fontconfig's compile-time prefix is a host build path. Override it with
    // the sandbox-local configuration before the engine initializes.
    std::env::set_var("FONTCONFIG_FILE", &config_path);
    std::env::set_var("FONTCONFIG_PATH", working_dir);
    Ok(())
}

fn c_path(value: *const c_char, label: &str) -> Result<PathBuf, String> {
    if value.is_null() {
        return Err(format!("{label} is null"));
    }

    let bytes = unsafe { CStr::from_ptr(value) }.to_bytes();
    let text = std::str::from_utf8(bytes).map_err(|_| format!("{label} is not valid UTF-8"))?;
    if text.is_empty() {
        return Err(format!("{label} is empty"));
    }
    Ok(PathBuf::from(text))
}

fn compile_impl(
    source: &[u8],
    working_dir: &Path,
    bundle_path: &Path,
) -> Result<Box<[u8]>, String> {
    if !working_dir.is_dir() {
        return Err(format!(
            "working directory does not exist: {}",
            working_dir.display()
        ));
    }
    if !bundle_path.exists() {
        return Err(format!("bundle does not exist: {}", bundle_path.display()));
    }

    // Passing a filesystem path here, rather than a URL, guarantees that the
    // network-backed bundle implementations are never created.
    let bundle = tectonic_bundles::detect_bundle(
        bundle_path.to_string_lossy().into_owned(),
        true,
        None,
    )
    .map_err(|e| format!("failed to open offline bundle: {e:#}"))?
    .ok_or_else(|| {
        format!(
            "unsupported offline bundle (expected a directory, .ttb, or .zip): {}",
            bundle_path.display()
        )
    })?;

    let format_cache = working_dir.join("tectonic-format-cache");
    std::fs::create_dir_all(&format_cache)
        .map_err(|e| format!("failed to create format cache: {e}"))?;
    let output_dir = working_dir.join("tectonic-output");
    std::fs::create_dir_all(&output_dir)
        .map_err(|e| format!("failed to create output directory: {e}"))?;
    let input_path = working_dir.join("foqos-input.tex");
    let pdf_path = output_dir.join("foqos-input.pdf");
    let log_path = output_dir.join("foqos-input.log");
    // Remove prior artifacts so a failed compile can never return an older PDF.
    let _ = std::fs::remove_file(&pdf_path);
    let _ = std::fs::remove_file(&log_path);
    std::fs::write(&input_path, source)
        .map_err(|e| format!("failed to write {}: {e}", input_path.display()))?;

    #[cfg(target_os = "ios")]
    configure_fontconfig(working_dir)?;

    let mut status = NoopStatusBackend::default();
    let mut builder = ProcessingSessionBuilder::default();
    builder
        .bundle(bundle)
        .primary_input_path(&input_path)
        .tex_input_name("foqos-input.tex")
        .filesystem_root(working_dir)
        .format_name("latex")
        .format_cache_path(&format_cache)
        .output_dir(&output_dir)
        .keep_logs(true)
        .keep_intermediates(false)
        .print_stdout(false)
        .output_format(OutputFormat::Pdf)
        .shell_escape_disabled();

    let mut session = builder
        .create(&mut status)
        .map_err(|e| format!("failed to initialize Tectonic: {e:#}"))?;
    if let Err(error) = session.run(&mut status) {
        // The driver error only says that the engine halted. The actionable
        // LaTeX diagnostic (missing package, undefined command, source line,
        // and so on) is written to the engine log. Preserve the tail because
        // it contains the actual error and remains small enough to send over
        // the Flutter method channel.
        let stdout_bytes = session.get_stdout_content();
        let mut file_data = session.into_file_data();
        let log_bytes = std::fs::read(&log_path).unwrap_or_else(|_| {
            if let Some(log_file) = file_data.remove("foqos-input.log") {
                log_file.data
            } else {
                stdout_bytes
            }
        });

        let log_string = String::from_utf8_lossy(&log_bytes);
        let log = log_string.trim();
        let generated_files = std::fs::read_dir(&output_dir)
            .ok()
            .into_iter()
            .flatten()
            .filter_map(|entry| entry.ok())
            .filter_map(|entry| entry.file_name().into_string().ok())
            .collect::<Vec<_>>()
            .join(", ");
        let invocation = format!(
            "Compiler: embedded Tectonic XeTeX\nArguments: non-interactive, file-line diagnostics, halt-on-error, PDF output\nWorking directory: {}\nInput path: {}\nOutput path: {}\nExit status: compile error (FFI code {COMPILE_ERROR})\nGenerated files: {}",
            working_dir.display(),
            input_path.display(),
            pdf_path.display(),
            if generated_files.is_empty() { "none" } else { &generated_files },
        );

        if log.is_empty() {
            return Err(format!("LaTeX compilation failed: {error:#}\n\n{invocation}"));
        }
        return Err(format!(
            "LaTeX compilation failed: {error:#}\n\n{invocation}\n\n{log}"
        ));
    }

    drop(session);
    std::fs::read(&pdf_path)
        .map(Vec::into_boxed_slice)
        .map_err(|e| format!("Tectonic succeeded but produced no PDF at {}: {e}", pdf_path.display()))
}

unsafe fn set_error(out_error: *mut *mut c_char, message: String) {
    if out_error.is_null() {
        return;
    }

    let message = message.replace('\0', " ");
    *out_error = CString::new(message).unwrap().into_raw();
}

/// Compile UTF-8 LaTeX source using a strictly local Tectonic resource bundle.
///
/// The returned PDF buffer belongs to Rust and must be released with
/// `foqos_tectonic_free_bytes`. Errors must be released with
/// `foqos_tectonic_free_string`.
#[no_mangle]
pub unsafe extern "C" fn foqos_tectonic_compile(
    source: *const u8,
    source_len: usize,
    working_dir: *const c_char,
    bundle_path: *const c_char,
    out_pdf: *mut *mut u8,
    out_pdf_len: *mut usize,
    out_error: *mut *mut c_char,
) -> i32 {
    if !out_pdf.is_null() {
        *out_pdf = ptr::null_mut();
    }
    if !out_pdf_len.is_null() {
        *out_pdf_len = 0;
    }
    if !out_error.is_null() {
        *out_error = ptr::null_mut();
    }

    if source.is_null() || out_pdf.is_null() || out_pdf_len.is_null() {
        set_error(out_error, "source and PDF output pointers are required".to_owned());
        return INVALID_ARGUMENT;
    }

    let working_dir = match c_path(working_dir, "working_dir") {
        Ok(path) => path,
        Err(message) => {
            set_error(out_error, message);
            return INVALID_ARGUMENT;
        }
    };
    let bundle_path = match c_path(bundle_path, "bundle_path") {
        Ok(path) => path,
        Err(message) => {
            set_error(out_error, message);
            return INVALID_ARGUMENT;
        }
    };
    let source = std::slice::from_raw_parts(source, source_len);

    match std::panic::catch_unwind(|| compile_impl(source, &working_dir, &bundle_path)) {
        Ok(Ok(pdf)) => {
            let len = pdf.len();
            let raw = Box::into_raw(pdf) as *mut u8;
            *out_pdf = raw;
            *out_pdf_len = len;
            OK
        }
        Ok(Err(message)) => {
            set_error(out_error, message);
            COMPILE_ERROR
        }
        Err(_) => {
            set_error(out_error, "Tectonic panicked while compiling the document".to_owned());
            PANIC
        }
    }
}

#[no_mangle]
pub unsafe extern "C" fn foqos_tectonic_free_bytes(bytes: *mut u8, len: usize) {
    if !bytes.is_null() {
        drop(Box::from_raw(ptr::slice_from_raw_parts_mut(bytes, len)));
    }
}

#[no_mangle]
pub unsafe extern "C" fn foqos_tectonic_free_string(message: *mut c_char) {
    if !message.is_null() {
        drop(CString::from_raw(message));
    }
}

#[no_mangle]
pub extern "C" fn foqos_tectonic_bridge_version() -> *const c_char {
    static VERSION: &[u8] = b"foqos-tectonic-bridge/0.1.0\0";
    VERSION.as_ptr().cast::<c_void>().cast::<c_char>()
}
