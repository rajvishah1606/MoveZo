class TripChatMessage {
  const TripChatMessage({
    required this.id,
    required this.tripId,
    required this.message,
    required this.senderRole,
    this.senderId,
    this.clientMessageId,
    this.createdAt,
    this.readAt,
    this.pending = false,
  });

  final String id;
  final int? tripId;
  final String message;
  final String senderRole;
  final int? senderId;
  final String? clientMessageId;
  final DateTime? createdAt;
  final DateTime? readAt;
  final bool pending;

  bool isMine(int? customerId) =>
      senderRole.toLowerCase() == 'customer' ||
      (customerId != null && senderId == customerId);

  TripChatMessage copyWith({DateTime? readAt, bool? pending}) =>
      TripChatMessage(
        id: id,
        tripId: tripId,
        message: message,
        senderRole: senderRole,
        senderId: senderId,
        clientMessageId: clientMessageId,
        createdAt: createdAt,
        readAt: readAt ?? this.readAt,
        pending: pending ?? this.pending,
      );

  factory TripChatMessage.fromJson(Map<String, dynamic> json) {
    final sender = _map(json['sender']);
    return TripChatMessage(
      id: (json['id'] ?? json['messageId'] ?? json['_id'] ?? '').toString(),
      tripId: _int(json['tripId'] ?? json['trip']?['id']),
      message: (json['message'] ?? json['text'] ?? '').toString(),
      senderRole: (json['senderRole'] ?? json['role'] ?? sender?['role'] ?? '')
          .toString(),
      senderId: _int(json['senderId'] ?? sender?['id']),
      clientMessageId: json['clientMessageId']?.toString(),
      createdAt: _date(
        json['createdAt'] ?? json['sentAt'] ?? json['timestamp'],
      ),
      readAt: _date(json['readAt']),
    );
  }

  static Map<String, dynamic>? _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : null;

  static int? _int(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '');

  static DateTime? _date(dynamic value) =>
      value == null ? null : DateTime.tryParse(value.toString())?.toLocal();
}
