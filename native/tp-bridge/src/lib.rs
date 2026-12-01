use std::ffi::{c_char, CStr, CString};
use std::ptr;

use wordsiv::engine::{GenParams, WordSiv};
use wordsiv::filter::CaseType;

/// Runs an FFI body, mapping a panic to `fallback`. The core inputs here are
/// arbitrary user font files; a panic in the parsers must degrade to a null
/// return, not unwind into Swift (which aborts the process). Relies on the
/// workspace building with the default panic = "unwind".
fn guard<T>(fallback: T, body: impl FnOnce() -> T) -> T {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(body)).unwrap_or(fallback)
}

// ---------------------------------------------------------------------------
// WordSiv lifecycle
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn wsv_create(seed: u64) -> *mut WordSiv {
    guard(ptr::null_mut(), || {
        let wsv = WordSiv::new(None, None, true, false, Some(seed));
        Box::into_raw(Box::new(wsv))
    })
}

#[no_mangle]
pub unsafe extern "C" fn wsv_free(ptr: *mut WordSiv) {
    if !ptr.is_null() {
        drop(Box::from_raw(ptr));
    }
}

#[no_mangle]
pub unsafe extern "C" fn wsv_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr));
    }
}

// ---------------------------------------------------------------------------
// WordSiv text generation
// ---------------------------------------------------------------------------

#[no_mangle]
pub unsafe extern "C" fn wsv_text(
    ptr: *mut WordSiv,
    glyphs: *const c_char,
    n_paras: u32,
    numbers: f64,
    rnd_punc: f64,
    para_sep: *const c_char,
    vocab: *const c_char,
    rnd: f64,
    top_k: u32,
    min_wl: u32,
    max_wl: u32,
    bias_chars: *const c_char,
    bias_strength: f64,
    words_per_sentence: u32,
    sentences_per_paragraph: u32,
) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let wsv = &mut *ptr;
        let bias_vec = if bias_chars.is_null() {
            vec![]
        } else {
            let s = CStr::from_ptr(bias_chars).to_str().unwrap_or("");
            if s.is_empty() {
                vec![]
            } else {
                s.split(',').map(|c| c.to_string()).collect()
            }
        };
        let mut params = GenParams {
            glyphs: c_str_to_option(glyphs),
            vocab: c_str_to_option(vocab),
            n_paras: n_paras as usize,
            numbers,
            rnd_punc,
            rnd,
            top_k: top_k as usize,
            min_wl: min_wl as usize,
            max_wl: if max_wl > 0 { Some(max_wl as usize) } else { None },
            bias_chars: bias_vec,
            bias_strength,
            para_sep: c_str_to_string(para_sep, " "),
            ..Default::default()
        };
        // 0 means "leave the engine default". Otherwise center a small spread on the
        // requested value so sentences/paragraphs vary naturally instead of being
        // uniform. The default UI values (15 words, 4 sentences) reproduce the
        // engine defaults (10..20 words, 3..5 sentences) exactly.
        if words_per_sentence > 0 {
            let v = words_per_sentence as usize;
            params.min_n_words = v.saturating_sub(5).max(1);
            params.max_n_words = v + 5;
        }
        if sentences_per_paragraph > 0 {
            let v = sentences_per_paragraph as usize;
            params.min_n_sents = v.saturating_sub(1).max(1);
            params.max_n_sents = v + 1;
        }
        match wsv.text(None, &params) {
            Ok(s) => string_to_c(s),
            Err(_) => ptr::null_mut(),
        }
    })
}

#[no_mangle]
pub unsafe extern "C" fn wsv_words(
    ptr: *mut WordSiv,
    glyphs: *const c_char,
    case_str: *const c_char,
    contains: *const c_char,
    n_words: u32,
    min_wl: u32,
    max_wl: u32,
    vocab: *const c_char,
    startswith: *const c_char,
    endswith: *const c_char,
    inner: *const c_char,
) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let wsv = &mut *ptr;
        let case = if case_str.is_null() {
            CaseType::Any
        } else {
            let s = CStr::from_ptr(case_str).to_str().unwrap_or("any");
            CaseType::from_str(s).unwrap_or(CaseType::Any)
        };
        let contains_vec = if contains.is_null() {
            vec![]
        } else {
            let s = CStr::from_ptr(contains).to_str().unwrap_or("");
            if s.is_empty() { vec![] } else { vec![s.to_string()] }
        };
        let inner_vec = if inner.is_null() {
            vec![]
        } else {
            let s = CStr::from_ptr(inner).to_str().unwrap_or("");
            if s.is_empty() { vec![] } else { vec![s.to_string()] }
        };
        let params = GenParams {
            glyphs: c_str_to_option(glyphs),
            vocab: c_str_to_option(vocab),
            case,
            contains: contains_vec,
            inner: inner_vec,
            startswith: c_str_to_option(startswith),
            endswith: c_str_to_option(endswith),
            n_words: Some(n_words as usize),
            min_wl: min_wl as usize,
            max_wl: if max_wl > 0 { Some(max_wl as usize) } else { None },
            ..Default::default()
        };
        match wsv.words(None, &params) {
            Ok(words) => string_to_c(words.join(" ")),
            Err(_) => ptr::null_mut(),
        }
    })
}

#[no_mangle]
pub unsafe extern "C" fn wsv_top_word(
    ptr: *mut WordSiv,
    glyphs: *const c_char,
    case_str: *const c_char,
    regexp: *const c_char,
    idx: u32,
    min_wl: u32,
    vocab: *const c_char,
) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let wsv = &mut *ptr;
        let case = if case_str.is_null() {
            CaseType::Any
        } else {
            let s = CStr::from_ptr(case_str).to_str().unwrap_or("any");
            CaseType::from_str(s).unwrap_or(CaseType::Any)
        };
        let params = GenParams {
            glyphs: c_str_to_option(glyphs),
            vocab: c_str_to_option(vocab),
            case,
            regexp: c_str_to_option(regexp),
            min_wl: min_wl as usize,
            ..Default::default()
        };
        match wsv.top_word(None, idx as usize, &params) {
            Ok(s) => string_to_c(s),
            Err(_) => ptr::null_mut(),
        }
    })
}

#[no_mangle]
pub unsafe extern "C" fn wsv_seed(ptr: *mut WordSiv, seed: u64) {
    let wsv = &mut *ptr;
    wsv.seed(seed);
}

// ---------------------------------------------------------------------------
// WordSiv vocab listing
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn wsv_list_vocabs() -> *mut c_char {
    guard(ptr::null_mut(), || {
        let wsv = WordSiv::new(None, None, true, false, None);
        let mut keys = wsv.list_vocabs();
        keys.sort();

        let items: Vec<serde_json::Value> = keys.iter().map(|k| {
            serde_json::json!({"key": k, "name": vocab_display_name(k)})
        }).collect();

        string_to_c(serde_json::Value::Array(items).to_string())
    })
}

fn vocab_display_name(key: &str) -> String {
    let name = match key {
        "af" => "Afrikaans",
        "ar" => "Arabic",
        "az" => "Azerbaijani",
        "bm" => "Bambara",
        "ca" => "Catalan",
        "cs" => "Czech",
        "cy" => "Welsh",
        "da" => "Danish",
        "dag" => "Dagbani",
        "de" => "German",
        "en" => "English",
        "eo" => "Esperanto",
        "es" => "Spanish",
        "et" => "Estonian",
        "eu" => "Basque",
        "fa" => "Farsi",
        "ff" => "Fula",
        "fi" => "Finnish",
        "fr" => "French",
        "gag" => "Gagauz",
        "gl" => "Galician",
        "gn" => "Guarani",
        "ha" => "Hausa",
        "haw" => "Hawaiian",
        "hr" => "Croatian",
        "hu" => "Hungarian",
        "id" => "Indonesian",
        "ig" => "Igbo",
        "is" => "Icelandic",
        "it" => "Italian",
        "kab" => "Kabyle",
        "kr" => "Kanuri",
        "ln" => "Lingala",
        "lt" => "Lithuanian",
        "lv" => "Latvian",
        "mad" => "Madurese",
        "mi" => "Māori",
        "min" => "Minangkabau",
        "ms" => "Malay",
        "mt" => "Maltese",
        "nah" => "Nahuatl",
        "nl" => "Dutch",
        "nn" => "Norwegian Nynorsk",
        "pl" => "Polish",
        "pt" => "Portuguese",
        "ro" => "Romanian",
        "se" => "Northern Sami",
        "sk" => "Slovak",
        "sl" => "Slovenian",
        "sv" => "Swedish",
        "sw" => "Swahili",
        "tl" => "Filipino",
        "tr" => "Turkish",
        "uz" => "Uzbek",
        "vi" => "Vietnamese",
        "xh" => "Xhosa",
        "yo" => "Yoruba",
        "ary" => "Moroccan Arabic",
        "azb" => "South Azerbaijani",
        "ckb" => "Central Kurdish (Sorani)",
        "glk" => "Gilaki",
        "ks" => "Kashmiri",
        "mzn" => "Mazandarani",
        "pnb" => "Western Punjabi",
        "ps" => "Pashto",
        "sd" => "Sindhi",
        "ug" => "Uyghur",
        "ur" => "Urdu",
        other => return other.to_string(),
    };
    name.to_string()
}

// ---------------------------------------------------------------------------
// Font analysis
// ---------------------------------------------------------------------------

#[repr(C)]
pub struct TPFontInfo {
    pub family_name: *mut c_char,
    pub subfamily_name: *mut c_char,
    pub weight: u16,
    pub width: u16,
    pub fs_selection: u16,
    pub is_variable: bool,
    pub slant: f64,
    pub optical_size: f64,
    pub axes_json: *mut c_char,
    pub features_json: *mut c_char,
}

#[no_mangle]
pub unsafe extern "C" fn tp_load_font(data: *const u8, len: usize) -> *mut TPFontInfo {
    guard(ptr::null_mut(), || unsafe {
        let slice = std::slice::from_raw_parts(data, len);
        let info = match tp_fonts::font_info::load_font_info(slice) {
            Some(i) => i,
            None => return ptr::null_mut(),
        };

        let axes_json = serde_axes_json(&info);
        let features_json = serde_features_json(&info);

        let result = Box::new(TPFontInfo {
            family_name: string_to_c(info.family_name),
            subfamily_name: string_to_c(info.subfamily_name),
            weight: info.weight,
            width: info.width,
            fs_selection: info.fs_selection,
            is_variable: info.is_variable,
            slant: info.slant,
            optical_size: info.optical_size,
            axes_json: string_to_c(axes_json),
            features_json: string_to_c(features_json),
        });
        Box::into_raw(result)
    })
}

#[no_mangle]
pub unsafe extern "C" fn tp_free_font_info(ptr: *mut TPFontInfo) {
    if ptr.is_null() { return; }
    let info = Box::from_raw(ptr);
    free_c_str(info.family_name);
    free_c_str(info.subfamily_name);
    free_c_str(info.axes_json);
    free_c_str(info.features_json);
}

#[no_mangle]
pub unsafe extern "C" fn tp_get_charset(data: *const u8, len: usize) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let slice = std::slice::from_raw_parts(data, len);
        string_to_c(tp_fonts::charset::filtered_charset(slice))
    })
}

/// JSON object mapping stylistic-set tags to their UI names from GSUB
/// FeatureParams, e.g. {"ss01":"Single-story a"}. Tags without a name are
/// omitted.
#[no_mangle]
pub unsafe extern "C" fn tp_get_feature_names_json(data: *const u8, len: usize) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let slice = std::slice::from_raw_parts(data, len);
        let map: serde_json::Map<String, serde_json::Value> =
            tp_fonts::font_info::get_feature_ui_names(slice)
                .into_iter()
                .map(|(tag, name)| (tag, serde_json::Value::String(name)))
                .collect();
        string_to_c(serde_json::Value::Object(map).to_string())
    })
}

#[no_mangle]
pub unsafe extern "C" fn tp_get_axes_json(data: *const u8, len: usize) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let slice = std::slice::from_raw_parts(data, len);
        match tp_fonts::axes::get_generation_axes(slice) {
            Some(axes) => {
                let items: Vec<serde_json::Value> = axes.iter().map(|a| {
                    let tag = std::str::from_utf8(&a.tag).unwrap_or("????");
                    serde_json::json!({"tag": tag, "values": a.values})
                }).collect();
                string_to_c(serde_json::Value::Array(items).to_string())
            }
            None => ptr::null_mut(),
        }
    })
}

#[no_mangle]
pub unsafe extern "C" fn tp_get_named_instances_json(data: *const u8, len: usize) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let slice = std::slice::from_raw_parts(data, len);
        let instances = tp_fonts::font_info::get_named_instances(slice);
        if instances.is_empty() {
            return ptr::null_mut();
        }

        let items: Vec<serde_json::Value> = instances.iter().map(|inst| {
            let coords: serde_json::Map<String, serde_json::Value> = inst.coordinates.iter().map(|(tag, val)| {
                let tag_str = std::str::from_utf8(tag).unwrap_or("????").to_string();
                (tag_str, serde_json::json!(val))
            }).collect();
            serde_json::json!({"name": inst.name, "coordinates": coords})
        }).collect();

        string_to_c(serde_json::Value::Array(items).to_string())
    })
}

#[no_mangle]
pub unsafe extern "C" fn tp_get_substitutions_json(data: *const u8, len: usize) -> *mut c_char {
    guard(ptr::null_mut(), || unsafe {
        let slice = std::slice::from_raw_parts(data, len);
        let subs = tp_fonts::substitutions::get_font_substitutions(slice);
        if subs.is_empty() {
            return ptr::null_mut();
        }

        let features: Vec<serde_json::Value> = subs.iter().map(|f| {
            let entries: Vec<serde_json::Value> = f.entries.iter().map(|e| {
                serde_json::json!({
                    "kind": e.kind,
                    "input": e.input_glyphs,
                    "output": e.output_glyphs,
                    "input_text": e.input_text,
                    "output_names": e.output_glyph_names,
                    "backtrack_text": e.backtrack_text,
                    "lookahead_text": e.lookahead_text,
                })
            }).collect();
            serde_json::json!({
                "tag": f.feature_tag,
                "entries": entries,
                "output_glyphs": f.output_glyphs,
            })
        }).collect();
        string_to_c(serde_json::Value::Array(features).to_string())
    })
}

// ---------------------------------------------------------------------------
// Version
// ---------------------------------------------------------------------------

#[no_mangle]
pub extern "C" fn tp_version() -> *const c_char {
    static VERSION: &[u8] = b"0.1.0\0";
    VERSION.as_ptr() as *const c_char
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

unsafe fn c_str_to_option(ptr: *const c_char) -> Option<String> {
    if ptr.is_null() {
        None
    } else {
        Some(CStr::from_ptr(ptr).to_str().unwrap_or("").to_string())
    }
}

fn c_str_to_string(ptr: *const c_char, default: &str) -> String {
    if ptr.is_null() {
        default.to_string()
    } else {
        unsafe { CStr::from_ptr(ptr).to_str().unwrap_or(default).to_string() }
    }
}

fn string_to_c(s: String) -> *mut c_char {
    CString::new(s).map(|c| c.into_raw()).unwrap_or(ptr::null_mut())
}

unsafe fn free_c_str(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(CString::from_raw(ptr));
    }
}

fn serde_axes_json(info: &tp_fonts::font_info::FontInfo) -> String {
    let items: Vec<serde_json::Value> = info.axes.iter().map(|a| {
        let tag = std::str::from_utf8(&a.tag).unwrap_or("????");
        serde_json::json!({"tag": tag, "min": a.min, "default": a.default, "max": a.max})
    }).collect();
    serde_json::Value::Array(items).to_string()
}

fn serde_features_json(info: &tp_fonts::font_info::FontInfo) -> String {
    serde_json::json!(info.features).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_wsv_text_generation() {
        let wsv = wsv_create(987654);
        assert!(!wsv.is_null());

        unsafe {
            let glyphs = CString::new("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz .,;:!?-").unwrap();
            let sep = CString::new(" ").unwrap();
            let en = CString::new("en").unwrap();
            let result = wsv_text(wsv, glyphs.as_ptr(), 2, 0.0, 0.0, sep.as_ptr(), en.as_ptr(), 0.0, 0, 1, 0, ptr::null(), 0.0, 0, 0);
            assert!(!result.is_null());
            let text = CStr::from_ptr(result).to_str().unwrap();
            assert!(!text.is_empty());
            eprintln!("generated text ({} chars): {}...", text.len(), &text[..text.len().min(100)]);
            wsv_free_string(result);

            wsv_free(wsv);
        }
    }

    #[test]
    fn test_wsv_words() {
        let wsv = wsv_create(987654);
        unsafe {
            let glyphs = CString::new("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz").unwrap();
            let case = CString::new("cap").unwrap();
            let en = CString::new("en").unwrap();
            let result = wsv_words(wsv, glyphs.as_ptr(), case.as_ptr(), ptr::null(), 3, 5, 14, en.as_ptr(), ptr::null(), ptr::null(), ptr::null());
            assert!(!result.is_null());
            let words = CStr::from_ptr(result).to_str().unwrap();
            assert!(!words.is_empty());
            eprintln!("words: {}", words);
            wsv_free_string(result);
            wsv_free(wsv);
        }
    }

    #[test]
    fn test_font_info_roundtrip() {
        let data = std::fs::read("../../SetsGroteskVF.ttf").expect("font file");
        unsafe {
            let info = tp_load_font(data.as_ptr(), data.len());
            assert!(!info.is_null());
            let family = CStr::from_ptr((*info).family_name).to_str().unwrap();
            assert!(family.contains("Sets Grotesk"), "family: {}", family);
            assert!((*info).is_variable);
            tp_free_font_info(info);
        }
    }

    #[test]
    fn test_charset_ffi() {
        let data = std::fs::read("../../SetsGroteskVF.ttf").expect("font file");
        unsafe {
            let result = tp_get_charset(data.as_ptr(), data.len());
            assert!(!result.is_null());
            let charset = CStr::from_ptr(result).to_str().unwrap();
            assert!(charset.contains('A'));
            assert_eq!(charset.chars().count(), 475);
            wsv_free_string(result);
        }
    }

    #[test]
    fn bench_wordsiv_speed() {
        use std::time::Instant;
        const ITERS: u32 = 200;

        let wsv = wsv_create(42);
        unsafe {
            let latin = CString::new("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz .,;:!?-'\"()").unwrap();
            let small = CString::new("abcdefghn").unwrap();
            let sep = CString::new("\n").unwrap();
            let en = CString::new("en").unwrap();
            let cap = CString::new("cap").unwrap();

            // Warm up
            let r = wsv_text(wsv, latin.as_ptr(), 1, 0.0, 0.0, sep.as_ptr(), en.as_ptr(), 0.0, 0, 1, 0, ptr::null(), 0.0, 0, 0);
            wsv_free_string(r);

            // Bench: text generation (full charset)
            let t0 = Instant::now();
            for _ in 0..ITERS {
                let r = wsv_text(wsv, latin.as_ptr(), 3, 0.1, 0.05, sep.as_ptr(), en.as_ptr(), 0.0, 0, 1, 0, ptr::null(), 0.0, 0, 0);
                wsv_free_string(r);
            }
            let text_full = t0.elapsed();

            // Bench: text generation (restricted charset)
            let t0 = Instant::now();
            for _ in 0..ITERS {
                let r = wsv_text(wsv, small.as_ptr(), 3, 0.0, 0.0, sep.as_ptr(), en.as_ptr(), 0.0, 0, 1, 0, ptr::null(), 0.0, 0, 0);
                wsv_free_string(r);
            }
            let text_small = t0.elapsed();

            // Bench: word filtering
            let t0 = Instant::now();
            for _ in 0..ITERS {
                let r = wsv_words(wsv, latin.as_ptr(), cap.as_ptr(), ptr::null(), 10, 4, 12, en.as_ptr(), ptr::null(), ptr::null(), ptr::null());
                wsv_free_string(r);
            }
            let words_full = t0.elapsed();

            // Bench: word filtering (restricted charset)
            let t0 = Instant::now();
            for _ in 0..ITERS {
                let r = wsv_words(wsv, small.as_ptr(), ptr::null(), ptr::null(), 10, 3, 8, en.as_ptr(), ptr::null(), ptr::null(), ptr::null());
                wsv_free_string(r);
            }
            let words_small = t0.elapsed();

            // Bench: top_word
            let t0 = Instant::now();
            for _ in 0..ITERS {
                let r = wsv_top_word(wsv, latin.as_ptr(), cap.as_ptr(), ptr::null(), 0, 4, en.as_ptr());
                wsv_free_string(r);
            }
            let top_full = t0.elapsed();

            wsv_free(wsv);

            eprintln!("\n=== wordsiv bitmask benchmark ({} iterations) ===", ITERS);
            eprintln!("text (full charset):      {:>8.2?} total, {:>8.2?}/call", text_full, text_full / ITERS);
            eprintln!("text (small charset):     {:>8.2?} total, {:>8.2?}/call", text_small, text_small / ITERS);
            eprintln!("words (full charset):     {:>8.2?} total, {:>8.2?}/call", words_full, words_full / ITERS);
            eprintln!("words (small charset):    {:>8.2?} total, {:>8.2?}/call", words_small, words_small / ITERS);
            eprintln!("top_word (full charset):  {:>8.2?} total, {:>8.2?}/call", top_full, top_full / ITERS);
        }
    }
}
