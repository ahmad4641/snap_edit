package com.snapedit.app;

import android.Manifest;
import android.app.Activity;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.ColorMatrix;
import android.graphics.ColorMatrixColorFilter;
import android.graphics.Paint;
import android.media.MediaScannerConnection;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.provider.MediaStore;
import android.provider.OpenableColumns;

import androidx.annotation.NonNull;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private static final String CHANNEL = "snapedit/gallery";
    private static final int REQUEST_PICK_IMAGE = 42;
    private static final int REQUEST_WRITE_PERMISSION = 43;

    private MethodChannel.Result pendingPickResult;
    private MethodChannel.Result pendingSaveResult;
    private byte[] pendingSaveBytes;
    private Map<String, Object> pendingSaveAdjustments;
    private String pendingSaveFormat;
    private int pendingSaveQuality;

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);

        new MethodChannel(
                flutterEngine.getDartExecutor().getBinaryMessenger(),
                CHANNEL
        ).setMethodCallHandler((call, result) -> {
            if ("pickImage".equals(call.method)) {
                pickImage(result);
            } else if ("saveEditedImage".equals(call.method)) {
                saveEditedImage(call, result);
            } else {
                result.notImplemented();
            }
        });
    }

    private void pickImage(MethodChannel.Result result) {
        if (pendingPickResult != null) {
            result.error("busy", "Another gallery request is already running.", null);
            return;
        }

        pendingPickResult = result;
        Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("image/*");
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        startActivityForResult(Intent.createChooser(intent, "Choose image"), REQUEST_PICK_IMAGE);
    }

    private void saveEditedImage(MethodCall call, MethodChannel.Result result) {
        byte[] bytes = call.argument("bytes");
        Map<String, Object> adjustments = call.argument("adjustments");
        String format = call.argument("format");
        Integer quality = call.argument("quality");

        if (bytes == null || bytes.length == 0) {
            result.error("empty_image", "No image bytes were provided.", null);
            return;
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q
                && checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE)
                != PackageManager.PERMISSION_GRANTED) {
            pendingSaveResult = result;
            pendingSaveBytes = bytes;
            pendingSaveAdjustments = adjustments;
            pendingSaveFormat = format;
            pendingSaveQuality = quality == null ? 95 : quality;
            requestPermissions(
                    new String[]{Manifest.permission.WRITE_EXTERNAL_STORAGE},
                    REQUEST_WRITE_PERMISSION
            );
            return;
        }

        performSave(bytes, adjustments, format, quality == null ? 95 : quality, result);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);

        if (requestCode != REQUEST_PICK_IMAGE || pendingPickResult == null) {
            return;
        }

        MethodChannel.Result result = pendingPickResult;
        pendingPickResult = null;

        if (resultCode != Activity.RESULT_OK || data == null || data.getData() == null) {
            result.success(null);
            return;
        }

        Uri uri = data.getData();
        try {
            byte[] bytes = readBytes(uri);
            Map<String, Object> response = new HashMap<>();
            response.put("bytes", bytes);
            response.put("name", displayName(uri));
            response.put("size", bytes.length);
            result.success(response);
        } catch (Exception exception) {
            result.error("pick_failed", exception.getMessage(), null);
        }
    }

    @Override
    public void onRequestPermissionsResult(
            int requestCode,
            @NonNull String[] permissions,
            @NonNull int[] grantResults
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);

        if (requestCode != REQUEST_WRITE_PERMISSION || pendingSaveResult == null) {
            return;
        }

        MethodChannel.Result result = pendingSaveResult;
        byte[] bytes = pendingSaveBytes;
        Map<String, Object> adjustments = pendingSaveAdjustments;
        String format = pendingSaveFormat;
        int quality = pendingSaveQuality;

        pendingSaveResult = null;
        pendingSaveBytes = null;
        pendingSaveAdjustments = null;
        pendingSaveFormat = null;

        if (grantResults.length == 0 || grantResults[0] != PackageManager.PERMISSION_GRANTED) {
            result.error("permission_denied", "Storage permission is required to save images.", null);
            return;
        }

        performSave(bytes, adjustments, format, quality, result);
    }

    private byte[] readBytes(Uri uri) throws Exception {
        ContentResolver resolver = getContentResolver();
        try (InputStream inputStream = resolver.openInputStream(uri);
             ByteArrayOutputStream outputStream = new ByteArrayOutputStream()) {
            if (inputStream == null) {
                throw new IllegalStateException("Unable to open selected image.");
            }

            byte[] buffer = new byte[16 * 1024];
            int read;
            while ((read = inputStream.read(buffer)) != -1) {
                outputStream.write(buffer, 0, read);
            }
            return outputStream.toByteArray();
        }
    }

    private String displayName(Uri uri) {
        String name = null;
        try (Cursor cursor = getContentResolver().query(uri, null, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                int index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (index >= 0) {
                    name = cursor.getString(index);
                }
            }
        } catch (Exception ignored) {
            // The original URI may not expose a display name.
        }

        if (name == null || name.trim().isEmpty()) {
            name = "SnapEdit_Image";
        }
        return name;
    }

    private void performSave(
            byte[] bytes,
            Map<String, Object> adjustments,
            String format,
            int quality,
            MethodChannel.Result result
    ) {
        Bitmap source = null;
        Bitmap edited = null;
        try {
            BitmapFactory.Options options = new BitmapFactory.Options();
            options.inPreferredConfig = Bitmap.Config.ARGB_8888;
            source = BitmapFactory.decodeStream(new ByteArrayInputStream(bytes), null, options);
            if (source == null) {
                result.error("decode_failed", "Selected image could not be decoded.", null);
                return;
            }

            edited = Bitmap.createBitmap(source.getWidth(), source.getHeight(), Bitmap.Config.ARGB_8888);
            Canvas canvas = new Canvas(edited);
            Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG | Paint.DITHER_FLAG);
            paint.setColorFilter(new ColorMatrixColorFilter(buildColorMatrix(adjustments)));
            canvas.drawBitmap(source, 0f, 0f, paint);

            ExportTarget target = exportTarget(format);
            String fileName = String.format(
                    Locale.US,
                    "SnapEdit_%d.%s",
                    System.currentTimeMillis(),
                    target.extension
            );

            Map<String, Object> response = writeToGallery(edited, target, fileName, quality);
            response.put("width", edited.getWidth());
            response.put("height", edited.getHeight());
            result.success(response);
        } catch (Exception exception) {
            result.error("save_failed", exception.getMessage(), null);
        } finally {
            if (source != null) {
                source.recycle();
            }
            if (edited != null) {
                edited.recycle();
            }
        }
    }

    private ColorMatrix buildColorMatrix(Map<String, Object> values) {
        float exposure = floatValue(values, "exposure");
        float contrastValue = floatValue(values, "contrast");
        float saturationValue = floatValue(values, "saturation");
        float warmth = floatValue(values, "warmth");
        float highlights = floatValue(values, "highlights");

        float saturation = clamp(1f + saturationValue / 100f, 0f, 2.2f);
        float contrast = clamp(1f + contrastValue / 100f, 0.25f, 2.4f);
        float brightness = (exposure * 2.55f) + (highlights * 1.4f);
        float translate = 128f * (1f - contrast) + brightness;
        float warmShift = warmth * 1.15f;

        float invSat = 1f - saturation;
        float r = 0.213f * invSat;
        float g = 0.715f * invSat;
        float b = 0.072f * invSat;

        return new ColorMatrix(new float[]{
                (r + saturation) * contrast, g * contrast, b * contrast, 0f, translate + warmShift,
                r * contrast, (g + saturation) * contrast, b * contrast, 0f, translate,
                r * contrast, g * contrast, (b + saturation) * contrast, 0f, translate - warmShift,
                0f, 0f, 0f, 1f, 0f
        });
    }

    private float floatValue(Map<String, Object> values, String key) {
        if (values == null || !values.containsKey(key)) {
            return 0f;
        }

        Object value = values.get(key);
        if (value instanceof Double) {
            return ((Double) value).floatValue();
        }
        if (value instanceof Float) {
            return (Float) value;
        }
        if (value instanceof Integer) {
            return ((Integer) value).floatValue();
        }
        if (value instanceof Long) {
            return ((Long) value).floatValue();
        }
        return 0f;
    }

    private float clamp(float value, float minimum, float maximum) {
        return Math.max(minimum, Math.min(maximum, value));
    }

    private ExportTarget exportTarget(String format) {
        String normalized = format == null ? "jpeg" : format.toLowerCase(Locale.US);
        if ("png".equals(normalized)) {
            return new ExportTarget(Bitmap.CompressFormat.PNG, "png", "image/png");
        }
        return new ExportTarget(Bitmap.CompressFormat.JPEG, "jpg", "image/jpeg");
    }

    private Map<String, Object> writeToGallery(
            Bitmap bitmap,
            ExportTarget target,
            String fileName,
            int quality
    ) throws Exception {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return writeModern(bitmap, target, fileName, quality);
        }
        return writeLegacy(bitmap, target, fileName, quality);
    }

    private Map<String, Object> writeModern(
            Bitmap bitmap,
            ExportTarget target,
            String fileName,
            int quality
    ) throws Exception {
        ContentValues values = new ContentValues();
        values.put(MediaStore.Images.Media.DISPLAY_NAME, fileName);
        values.put(MediaStore.Images.Media.MIME_TYPE, target.mimeType);
        values.put(
                MediaStore.Images.Media.RELATIVE_PATH,
                Environment.DIRECTORY_PICTURES + File.separator + "SnapEdit"
        );
        values.put(MediaStore.Images.Media.IS_PENDING, 1);

        ContentResolver resolver = getContentResolver();
        Uri uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
        if (uri == null) {
            throw new IllegalStateException("Gallery did not return a save location.");
        }

        try (OutputStream outputStream = resolver.openOutputStream(uri)) {
            if (outputStream == null) {
                throw new IllegalStateException("Unable to open gallery save stream.");
            }
            bitmap.compress(target.compressFormat, normalizedQuality(target, quality), outputStream);
        }

        values.clear();
        values.put(MediaStore.Images.Media.IS_PENDING, 0);
        resolver.update(uri, values, null, null);

        Map<String, Object> response = new HashMap<>();
        response.put("uri", uri.toString());
        response.put("name", fileName);
        response.put("mimeType", target.mimeType);
        response.put("path", "Pictures/SnapEdit/" + fileName);
        return response;
    }

    private Map<String, Object> writeLegacy(
            Bitmap bitmap,
            ExportTarget target,
            String fileName,
            int quality
    ) throws Exception {
        File pictures = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES);
        File directory = new File(pictures, "SnapEdit");
        if (!directory.exists() && !directory.mkdirs()) {
            throw new IllegalStateException("Unable to create SnapEdit gallery folder.");
        }

        File file = new File(directory, fileName);
        try (FileOutputStream outputStream = new FileOutputStream(file)) {
            bitmap.compress(target.compressFormat, normalizedQuality(target, quality), outputStream);
        }

        MediaScannerConnection.scanFile(
                this,
                new String[]{file.getAbsolutePath()},
                new String[]{target.mimeType},
                null
        );

        Map<String, Object> response = new HashMap<>();
        response.put("uri", Uri.fromFile(file).toString());
        response.put("name", fileName);
        response.put("mimeType", target.mimeType);
        response.put("path", file.getAbsolutePath());
        return response;
    }

    private int normalizedQuality(ExportTarget target, int quality) {
        if (target.compressFormat == Bitmap.CompressFormat.PNG) {
            return 100;
        }
        return Math.max(70, Math.min(100, quality));
    }

    private static class ExportTarget {
        final Bitmap.CompressFormat compressFormat;
        final String extension;
        final String mimeType;

        ExportTarget(Bitmap.CompressFormat compressFormat, String extension, String mimeType) {
            this.compressFormat = compressFormat;
            this.extension = extension;
            this.mimeType = mimeType;
        }
    }
}
