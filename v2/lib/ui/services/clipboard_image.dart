import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// 把图片字节写入系统剪贴板：Windows 用 Win32 CF_DIB，Android 走 MethodChannel。
class ClipboardImage {
  const ClipboardImage._();

  static const MethodChannel _channel = MethodChannel(
    'bookmarkhub/clipboard_image',
  );

  static Future<bool> copyBytes(Uint8List bytes) async {
    if (Platform.isWindows) return _copyWindows(bytes);
    if (Platform.isAndroid) {
      try {
        final bool? ok = await _channel.invokeMethod<bool>(
          'copyImage',
          <String, Object>{'bytes': bytes},
        );
        return ok == true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  static Future<bool> _copyWindows(Uint8List encoded) async {
    final Uint8List? dib = await _buildDib(encoded);
    if (dib == null) return false;
    final Pointer<Void> mem = _globalAlloc(0x0002, dib.length);
    if (mem == nullptr) return false;
    final Pointer<Void> locked = _globalLock(mem);
    if (locked == nullptr) {
      _globalFree(mem);
      return false;
    }
    locked.cast<Uint8>().asTypedList(dib.length).setAll(0, dib);
    _globalUnlock(mem);
    final Pointer<Void> owner = _clipboardOwnerWindow();
    if (owner == nullptr) {
      _globalFree(mem);
      return false;
    }
    bool opened = false;
    for (int i = 0; i < 10; i++) {
      if (_openClipboard(owner) != 0) {
        opened = true;
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    if (!opened) {
      _globalFree(mem);
      return false;
    }
    _emptyClipboard();
    final Pointer<Void> result = _setClipboardData(8, mem); // CF_DIB
    _closeClipboard();
    if (result == nullptr) {
      _globalFree(mem);
      return false;
    }
    return true;
  }

  /// 把 PNG/JPEG 等编码字节解码为 32bpp 自底向上的 CF_DIB 数据。
  static Future<Uint8List?> _buildDib(Uint8List encoded) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(encoded);
      final ui.FrameInfo frame = await codec.getNextFrame();
      image = frame.image;
      final int width = image.width;
      final int height = image.height;
      if (width <= 0 || height <= 0) return null;
      final ByteData? raw = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (raw == null) return null;
      final Uint8List src = raw.buffer.asUint8List(
        raw.offsetInBytes,
        raw.lengthInBytes,
      );
      final int pixelBytes = width * height * 4;
      final Uint8List out = Uint8List(40 + pixelBytes);
      final ByteData header = ByteData.view(out.buffer, 0, 40);
      header.setUint32(0, 40, Endian.little); // biSize
      header.setInt32(4, width, Endian.little); // biWidth
      header.setInt32(8, height, Endian.little); // biHeight (bottom-up)
      header.setUint16(12, 1, Endian.little); // biPlanes
      header.setUint16(14, 32, Endian.little); // biBitCount
      header.setUint32(16, 0, Endian.little); // BI_RGB
      header.setUint32(20, pixelBytes, Endian.little);
      header.setInt32(24, 2835, Endian.little);
      header.setInt32(28, 2835, Endian.little);
      for (int y = 0; y < height; y++) {
        final int srcRow = (height - 1 - y) * width * 4;
        final int dstRow = 40 + y * width * 4;
        for (int x = 0; x < width; x++) {
          final int s = srcRow + x * 4;
          final int d = dstRow + x * 4;
          out[d] = src[s + 2]; // B
          out[d + 1] = src[s + 1]; // G
          out[d + 2] = src[s]; // R
          out[d + 3] = 0xFF;
        }
      }
      return out;
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}

final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');
final DynamicLibrary _kernel32 = DynamicLibrary.open('kernel32.dll');

/// 隐藏剪贴板所有者窗口：必须用非空 HWND 调 OpenClipboard，
/// 否则 EmptyClipboard 会把 owner 置空，随后 SetClipboardData 必然失败。
Pointer<Void> _clipboardOwner = nullptr;

Pointer<Void> _clipboardOwnerWindow() {
  if (_clipboardOwner != nullptr) return _clipboardOwner;
  final Pointer<Uint8> cls = _globalAlloc(0x0002, 8).cast<Uint8>();
  if (cls == nullptr) return nullptr;
  const String name = 'STATIC';
  for (int i = 0; i < name.length; i++) {
    cls[i] = name.codeUnitAt(i);
  }
  cls[name.length] = 0;
  final Pointer<Void> hwnd = _createWindowExA(
    0,
    cls.cast<Int8>(),
    nullptr,
    0,
    0,
    0,
    0,
    0,
    nullptr,
    nullptr,
    _getModuleHandleW(nullptr),
    nullptr,
  );
  if (hwnd != nullptr) _clipboardOwner = hwnd;
  return hwnd;
}

typedef _CreateWindowExANative =
    Pointer<Void> Function(
      Uint32 dwExStyle,
      Pointer<Int8> lpClassName,
      Pointer<Int8> lpWindowName,
      Uint32 dwStyle,
      Int32 x,
      Int32 y,
      Int32 nWidth,
      Int32 nHeight,
      Pointer<Void> hWndParent,
      Pointer<Void> hMenu,
      Pointer<Void> hInstance,
      Pointer<Void> lpParam,
    );
typedef _CreateWindowExADart =
    Pointer<Void> Function(
      int dwExStyle,
      Pointer<Int8> lpClassName,
      Pointer<Int8> lpWindowName,
      int dwStyle,
      int x,
      int y,
      int nWidth,
      int nHeight,
      Pointer<Void> hWndParent,
      Pointer<Void> hMenu,
      Pointer<Void> hInstance,
      Pointer<Void> lpParam,
    );
final _CreateWindowExADart _createWindowExA = _user32
    .lookupFunction<_CreateWindowExANative, _CreateWindowExADart>(
      'CreateWindowExA',
    );

typedef _GetModuleHandleWNative = Pointer<Void> Function(Pointer<Void>);
typedef _GetModuleHandleWDart = Pointer<Void> Function(Pointer<Void>);
final _GetModuleHandleWDart _getModuleHandleW = _kernel32
    .lookupFunction<_GetModuleHandleWNative, _GetModuleHandleWDart>(
      'GetModuleHandleW',
    );

typedef _OpenClipboardNative = Int32 Function(Pointer<Void> hWnd);
typedef _OpenClipboardDart = int Function(Pointer<Void> hWnd);
final _OpenClipboardDart _openClipboard = _user32
    .lookupFunction<_OpenClipboardNative, _OpenClipboardDart>(
      'OpenClipboard',
    );

typedef _EmptyClipboardNative = Int32 Function();
typedef _EmptyClipboardDart = int Function();
final _EmptyClipboardDart _emptyClipboard = _user32
    .lookupFunction<_EmptyClipboardNative, _EmptyClipboardDart>(
      'EmptyClipboard',
    );

typedef _SetClipboardDataNative =
    Pointer<Void> Function(Uint32 uFormat, Pointer<Void> hMem);
typedef _SetClipboardDataDart =
    Pointer<Void> Function(int uFormat, Pointer<Void> hMem);
final _SetClipboardDataDart _setClipboardData = _user32
    .lookupFunction<_SetClipboardDataNative, _SetClipboardDataDart>(
      'SetClipboardData',
    );

typedef _CloseClipboardNative = Int32 Function();
typedef _CloseClipboardDart = int Function();
final _CloseClipboardDart _closeClipboard = _user32
    .lookupFunction<_CloseClipboardNative, _CloseClipboardDart>(
      'CloseClipboard',
    );

typedef _GlobalAllocNative = Pointer<Void> Function(Uint32 uFlags, IntPtr dwBytes);
typedef _GlobalAllocDart = Pointer<Void> Function(int uFlags, int dwBytes);
final _GlobalAllocDart _globalAlloc = _kernel32
    .lookupFunction<_GlobalAllocNative, _GlobalAllocDart>('GlobalAlloc');

typedef _GlobalLockNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _GlobalLockDart = Pointer<Void> Function(Pointer<Void> hMem);
final _GlobalLockDart _globalLock = _kernel32
    .lookupFunction<_GlobalLockNative, _GlobalLockDart>('GlobalLock');

typedef _GlobalUnlockNative = Int32 Function(Pointer<Void> hMem);
typedef _GlobalUnlockDart = int Function(Pointer<Void> hMem);
final _GlobalUnlockDart _globalUnlock = _kernel32
    .lookupFunction<_GlobalUnlockNative, _GlobalUnlockDart>('GlobalUnlock');

typedef _GlobalFreeNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _GlobalFreeDart = Pointer<Void> Function(Pointer<Void> hMem);
final _GlobalFreeDart _globalFree = _kernel32
    .lookupFunction<_GlobalFreeNative, _GlobalFreeDart>('GlobalFree');
