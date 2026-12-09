final RegExp _videoExtensions = RegExp(
  r'\.(mp4|m4v|mov|webm|ogv)($|[?#])',
  caseSensitive: false,
);

bool isVideoUrl(String? path) {
  if (path == null || path.isEmpty) return false;
  return _videoExtensions.hasMatch(path);
}

const int kMaxVideoMb = 100;
const int kMaxVideoBytes = kMaxVideoMb * 1024 * 1024;

const int kMaxImageMb = 10;
const int kMaxImageBytes = kMaxImageMb * 1024 * 1024;
