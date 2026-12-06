import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow_mobile/models/comment.dart';
import 'package:taskflow_mobile/models/project.dart';
import 'package:taskflow_mobile/models/task_item.dart';
import 'package:taskflow_mobile/screens/task_detail_screen.dart';
import 'package:taskflow_mobile/services/api_exception.dart';
import 'package:taskflow_mobile/services/api_service.dart';

// Gerçek API yerine bellekteki verilerle çalışan sahte servis
class FakeApiService extends ApiService {
  FakeApiService(this.comments) : super(dio: Dio());

  List<Comment> comments;

  // Çağrı kayıtları: testte "API'ye gitti mi?" kontrolü için
  final List<String> addedTexts = [];
  final List<int> deletedIds = [];

  // true ise görev yüklenemez (hata ekranı testi)
  bool failTask = false;

  @override
  Future<TaskItem> getTask(int taskId) async {
    if (failTask) {
      throw const ApiException('Görev bulunamadı.', statusCode: 404);
    }
    return TaskItem(
      id: taskId,
      title: 'Yorum ekranı',
      description: 'Görev detayında yorumlar listelenecek',
      status: TaskStatus.inProgress,
      projectId: 1,
      assignedUserName: 'Onur Alkan',
      dueDate: DateTime(2099, 1, 1),
    );
  }

  @override
  Future<Project> getProject(int id) async => Project(
        id: id,
        name: 'Mobil Uygulama',
        teamId: 1,
        teamName: 'TaskFlow Ekibi',
      );

  @override
  Future<List<Comment>> getTaskComments(int taskId) async => List.of(comments);

  @override
  Future<Comment> addComment(int taskId, String text) async {
    addedTexts.add(text);
    return Comment(
      id: 100,
      text: text,
      createdAt: DateTime(2026, 12, 6, 12),
      taskItemId: taskId,
      userId: 'me',
      userFullName: 'Onur Alkan',
    );
  }

  @override
  Future<void> deleteComment(int commentId) async {
    deletedIds.add(commentId);
  }
}

List<Comment> sampleComments() => [
      Comment(
        id: 1,
        text: 'Benim yorumum',
        createdAt: DateTime(2026, 12, 5, 10),
        taskItemId: 7,
        userId: 'me',
        userFullName: 'Onur Alkan',
      ),
      Comment(
        id: 2,
        text: 'Zeynep\'in yorumu',
        createdAt: DateTime(2026, 12, 5, 11),
        taskItemId: 7,
        userId: 'other',
        userFullName: 'Zeynep Akçay',
      ),
    ];

Future<void> pumpDetail(
  WidgetTester tester,
  FakeApiService api, {
  bool isAdmin = false,
  Size size = const Size(400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    home: TaskDetailScreen(
      projectId: 1,
      taskId: 7,
      currentUserId: 'me',
      isAdmin: isAdmin,
      api: api,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Görev bilgileri ve yorumlar görünüyor', (tester) async {
    await pumpDetail(tester, FakeApiService(sampleComments()));

    expect(find.text('Yorum ekranı'), findsOneWidget);
    expect(find.text('Devam Ediyor'), findsOneWidget);
    expect(find.text('Mobil Uygulama'), findsOneWidget);
    expect(find.text('TaskFlow Ekibi'), findsOneWidget);
    expect(find.text('Yorumlar (2)'), findsOneWidget);
    expect(find.text('Onur Alkan (sen)'), findsOneWidget);
    expect(find.text('Zeynep Akçay'), findsOneWidget);
  });

  testWidgets('Sil butonu sadece kendi yorumunda', (tester) async {
    await pumpDetail(tester, FakeApiService(sampleComments()));

    expect(find.byTooltip('Yorumu sil'), findsOneWidget);
  });

  testWidgets('Admin tüm yorumları silebilir', (tester) async {
    await pumpDetail(tester, FakeApiService(sampleComments()), isAdmin: true);

    expect(find.byTooltip('Yorumu sil'), findsNWidgets(2));
  });

  testWidgets('Boş yorum gönderilmiyor, doğrulama mesajı çıkıyor',
      (tester) async {
    final api = FakeApiService([]);
    await pumpDetail(tester, api);

    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    expect(find.text('Yorum metni boş olamaz.'), findsOneWidget);
    expect(api.addedTexts, isEmpty);
  });

  testWidgets('Yorum gönderilince listeye ekleniyor, alan temizleniyor',
      (tester) async {
    final api = FakeApiService([]);
    await pumpDetail(tester, api);

    expect(find.text('Henüz yorum yok.\nİlk yorumu sen yaz.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  Bitti sayılır  ');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pumpAndSettle();

    // Baştaki/sondaki boşluklar kırpılıp gönderilir
    expect(api.addedTexts, ['Bitti sayılır']);
    expect(find.text('Bitti sayılır'), findsOneWidget);
    expect(find.text('Yorumlar (1)'), findsOneWidget);
    // Alan boşaldı ve "boş olamaz" hatası çıkmadı
    expect(find.text('Yorum metni boş olamaz.'), findsNothing);
    final field = tester.widget<TextFormField>(find.byType(TextFormField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('Onaylanınca kendi yorumu siliniyor', (tester) async {
    final api = FakeApiService(sampleComments());
    await pumpDetail(tester, api);

    await tester.tap(find.byTooltip('Yorumu sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();

    expect(api.deletedIds, [1]);
    expect(find.text('Benim yorumum'), findsNothing);
    expect(find.text('Yorumlar (1)'), findsOneWidget);
  });

  testWidgets('Vazgeç denince yorum silinmiyor', (tester) async {
    final api = FakeApiService(sampleComments());
    await pumpDetail(tester, api);

    await tester.tap(find.byTooltip('Yorumu sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(api.deletedIds, isEmpty);
    expect(find.text('Benim yorumum'), findsOneWidget);
  });

  testWidgets('Görev yüklenemezse hata ve tekrar dene', (tester) async {
    final api = FakeApiService([])..failTask = true;
    await pumpDetail(tester, api);

    expect(find.text('Görev bulunamadı.'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  testWidgets('Tablette bilgiler ve yorumlar yan yana', (tester) async {
    await pumpDetail(
      tester,
      FakeApiService(sampleComments()),
      size: const Size(1100, 800),
    );

    expect(find.byType(VerticalDivider), findsOneWidget);
    expect(find.text('Yorum ekranı'), findsOneWidget);
    expect(find.text('Benim yorumum'), findsOneWidget);
  });
}
