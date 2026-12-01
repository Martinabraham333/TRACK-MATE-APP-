class NoteModel {
  final int id;
  final String title;
  final String content;
  final String createdAt;
  final String updatedAt;

  const NoteModel({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
  });

  factory NoteModel.fromMap(Map<String, dynamic> map) {
    return NoteModel(
      id: (map['NOTE_ID'] as num).toInt(),
      title: (map['TITLE'] ?? '').toString(),
      content: (map['CONTENT'] ?? '').toString(),
      createdAt: (map['CREATED_AT'] ?? '').toString(),
      updatedAt: (map['UPDATED_AT'] ?? '').toString(),
    );
  }
}
