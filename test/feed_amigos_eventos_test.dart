import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/perfil/feed_amigos_screen.dart';

void main() {
  final timestamp = Timestamp.fromDate(DateTime.utc(2026, 12, 2));

  test('solo muestra eventos reales con autor, tipo y fecha válidos', () {
    expect(FriendFeedEventPolicy.isVisible('amigo', {
      'actorUid': 'amigo',
      'kind': 'level_up',
      'level': 3,
      'createdAt': timestamp,
    }), isTrue);
    expect(FriendFeedEventPolicy.isVisible('otro', {
      'actorUid': 'amigo',
      'kind': 'level_up',
      'level': 3,
      'createdAt': timestamp,
    }), isFalse);
    expect(FriendFeedEventPolicy.isVisible('amigo', {
      'actorUid': 'amigo',
      'kind': 'level_up',
      'level': 3,
      'createdAt': 'ayer',
    }), isFalse);
    expect(FriendFeedEventPolicy.isVisible('amigo', {
      'actorUid': 'amigo',
      'kind': 'habit_completed',
      'createdAt': timestamp,
    }), isFalse);
    expect(FriendFeedEventPolicy.isVisible('amigo', {
      'actorUid': 'amigo',
      'kind': 'achievement_unlocked',
      'achievementId': 'inventado',
      'createdAt': timestamp,
    }), isFalse);
    expect(FriendFeedEventPolicy.isVisible('amigo', {
      'actorUid': 'amigo',
      'kind': 'achievement_unlocked',
      'achievementId': 'primera_meta',
      'createdAt': timestamp,
    }), isTrue);
  });
}
