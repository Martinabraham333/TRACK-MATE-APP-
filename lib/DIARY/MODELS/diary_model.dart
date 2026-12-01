class DiaryEntryModel {
  final int? entryId;
  final String date; // yyyy-MM-dd
  final String title;
  final String content;
  final String mood;
  final String updatedAt;

  const DiaryEntryModel({
    this.entryId,
    required this.date,
    required this.title,
    required this.content,
    required this.mood,
    required this.updatedAt,
  });
}
