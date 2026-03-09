class VaultFile {
  final String id;
  final String name;
  final String mimeType;
  final int size;
  final int encryptedSize;
  final DateTime createdAt;
  final String? folderId;
  final String? thumbnail; // base64 thumbnail for images

  VaultFile({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.encryptedSize,
    required this.createdAt,
    this.folderId,
    this.thumbnail,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'mimeType': mimeType,
    'size': size,
    'encryptedSize': encryptedSize,
    'createdAt': createdAt.toIso8601String(),
    'folderId': folderId,
    'thumbnail': thumbnail,
  };

  factory VaultFile.fromMap(Map<String, dynamic> map) => VaultFile(
    id: map['id'] as String,
    name: map['name'] as String,
    mimeType: map['mimeType'] as String? ?? 'application/octet-stream',
    size: map['size'] as int? ?? 0,
    encryptedSize: map['encryptedSize'] as int? ?? 0,
    createdAt: DateTime.parse(map['createdAt'] as String),
    folderId: map['folderId'] as String?,
    thumbnail: map['thumbnail'] as String?,
  );

  String get fileTypeIcon {
    if (mimeType.startsWith('image/')) return '🖼️';
    if (mimeType.startsWith('video/')) return '🎬';
    if (mimeType.startsWith('audio/')) return '🎵';
    if (mimeType.contains('pdf')) return '📄';
    if (mimeType.contains('zip') || mimeType.contains('rar')) return '📦';
    if (mimeType.contains('text/')) return '📝';
    return '📎';
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
