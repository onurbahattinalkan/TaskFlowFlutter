// API'deki CommentDto'nun Dart karşılığı
class Comment {
  final int id;
  final String text;
  final DateTime createdAt;
  final int taskItemId;

  // Yorumu yazan; sil butonunu sadece kendi yorumunda göstermek için Id lazım
  final String userId;
  final String userFullName;

  const Comment({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.taskItemId,
    required this.userId,
    required this.userFullName,
  });

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: json['id'] as int,
      text: json['text'] as String? ?? '',
      // API UTC gönderir ("...Z"); ekranda telefonun saatine göre görünsün
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      taskItemId: json['taskItemId'] as int,
      userId: json['userId'] as String? ?? '',
      userFullName: json['userFullName'] as String? ?? '',
    );
  }
}
