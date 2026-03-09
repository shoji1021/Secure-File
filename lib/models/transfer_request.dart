enum TransferStatus { pending, accepted, rejected, expired }

class TransferRequest {
  final String id;
  final String fromUserId;
  final String toUserId;
  final String fileName;
  final String mimeType;
  final String encryptedData;
  final String transferKey;
  final DateTime createdAt;
  final TransferStatus status;

  TransferRequest({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    required this.fileName,
    required this.mimeType,
    required this.encryptedData,
    required this.transferKey,
    required this.createdAt,
    required this.status,
  });

  TransferRequest copyWith({TransferStatus? status}) => TransferRequest(
    id: id,
    fromUserId: fromUserId,
    toUserId: toUserId,
    fileName: fileName,
    mimeType: mimeType,
    encryptedData: encryptedData,
    transferKey: transferKey,
    createdAt: createdAt,
    status: status ?? this.status,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'fromUserId': fromUserId,
    'toUserId': toUserId,
    'fileName': fileName,
    'mimeType': mimeType,
    'encryptedData': encryptedData,
    'transferKey': transferKey,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
  };

  factory TransferRequest.fromMap(Map<String, dynamic> map) => TransferRequest(
    id: map['id'] as String,
    fromUserId: map['fromUserId'] as String,
    toUserId: map['toUserId'] as String,
    fileName: map['fileName'] as String,
    mimeType: map['mimeType'] as String? ?? 'application/octet-stream',
    encryptedData: map['encryptedData'] as String,
    transferKey: map['transferKey'] as String,
    createdAt: DateTime.parse(map['createdAt'] as String),
    status: TransferStatus.values.firstWhere(
      (s) => s.name == map['status'],
      orElse: () => TransferStatus.pending,
    ),
  );
}
