import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/features/finding_driver/provider/finding_driver_provider.dart';

void main() {
  test('maps joined history, messages, and read receipts', () {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);

    provider.handleChatEvent('chat:joined', {
      'data': {
        'tripId': 123,
        'messages': [
          {
            'id': 'm-1',
            'tripId': 123,
            'message': 'Driver is on the way',
            'senderRole': 'driver',
            'createdAt': '2026-10-07T10:00:00Z',
          },
        ],
      },
    });

    expect(provider.joinedChatTripId, 123);
    expect(provider.chatMessages.single.id, 'm-1');
    expect(provider.chatMessages.single.message, 'Driver is on the way');

    provider.handleChatEvent('chat:message', {
      'data': {
        'id': 'm-2',
        'tripId': 123,
        'message': 'Reached the pickup gate',
        'senderRole': 'driver',
      },
    });
    expect(provider.chatMessages.map((message) => message.id), ['m-1', 'm-2']);

    provider.handleChatEvent('chat:read', {
      'data': {'messageId': 'm-2', 'readAt': '2026-10-07T10:01:00Z'},
    });
    expect(provider.chatMessages.last.readAt, isNotNull);
  });

  test('closes chat when the trip is delivered', () async {
    final provider = FindingDriverProvider();
    addTearDown(provider.dispose);
    provider.handleServerEvent('trip:status', {
      'data': {'tripId': 123, 'status': 'completed', 'uiStatus': 'delivered'},
    });

    expect(provider.isChatClosed, isTrue);
    expect(await provider.sendChatMessage(123, 'Hello'), isFalse);
    expect(provider.chatError, 'Trip chat is closed.');
  });
}
