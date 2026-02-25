use image::GenericImageView;
use image::codecs::jpeg::JpegEncoder;
use image::io::Reader;
use std::io::Cursor;

pub fn load_image_optimized(path: String) -> Vec<u8> {
    // 1. 加载原图（解除默认内存限制，避免大图解码时报 InsufficientMemory）
    let mut reader = Reader::open(&path)
        .expect("Failed to open file")
        .with_guessed_format()
        .expect("Failed to guess format");
    reader.no_limits();
    let img = reader.decode().expect("Failed to decode image");
    let (width, height) = img.dimensions();
    
    // 2. 高质量缩放逻辑 (Lanczos3)
    let target_width = if width > 2000 { 2000 } else { width };
    let scaled = img.resize(
        target_width, 
        ((height as f32) * (target_width as f32 / width as f32)) as u32, 
        image::imageops::FilterType::Lanczos3
    );

    // 3. 将缩放后的图像编码为 JPEG 传回 Flutter
    let mut buffer = Cursor::new(Vec::new());
    let mut encoder = JpegEncoder::new_with_quality(&mut buffer, 90);
    encoder.encode_image(&scaled).expect("Failed to encode image");
    
    buffer.into_inner()
}
