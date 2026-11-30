class SupportFaq {
  const SupportFaq({
    required this.id,
    required this.question,
    required this.answer,
    this.category,
    this.sortOrder = 0,
  });

  final int id;
  final String question;
  final String answer;
  final String? category;
  final int sortOrder;

  factory SupportFaq.fromJson(Map<String, dynamic> json) => SupportFaq(
    id: _int(json['id']),
    question: '${json['question'] ?? ''}'.trim(),
    answer: '${json['answer'] ?? ''}'.trim(),
    category: _textOrNull(json['category']),
    sortOrder: _int(json['sortOrder']),
  );

  static int _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  static String? _textOrNull(dynamic value) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty ? null : text;
  }
}
