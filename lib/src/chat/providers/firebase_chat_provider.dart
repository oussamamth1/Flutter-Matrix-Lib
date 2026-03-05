// // lib/src/chat/providers/firebase_chat_provider.dart
// import 'dart:async';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_storage/firebase_storage.dart';
// import 'package:zt_lib_chat/src/chat/abstractions/chat_message.dart';
// import 'package:zt_lib_chat/src/chat/abstractions/chat_room.dart';
// import 'package:zt_lib_chat/src/chat/abstractions/providers/chat_provider_interface.dart';
// import 'package:zt_lib_chat/src/internal/logging.dart';
// import 'dart:io';

// class FirebaseChatProvider implements ChatProviderInterface {
//   final FirebaseFirestore _db;
//   final FirebaseStorage _storage;
//   final String currentUserId;

//   FirebaseChatProvider({
//     required this.currentUserId,
//     FirebaseFirestore? firestore,
//     FirebaseStorage? storage,
//   })  : _db = firestore ?? FirebaseFirestore.instance,
//         _storage = storage ?? FirebaseStorage.instance;

//   // ── Collection refs ────────────────────────────────────

//   CollectionReference get _rooms => _db.collection('rooms');
//   CollectionReference _messages(String roomId) =>
//       _db.collection('rooms').doc(roomId).collection('messages');

//   // ── Mappers ────────────────────────────────────────────

//   ChatMessage _toMessage(Map<String, dynamic> doc, String id) => ChatMessage(
//         id: id,
//         body: doc['text'] ?? '',
//         senderId: doc['senderId'] ?? '',
//         timestamp: (doc['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
//         type: _mapType(doc['type'] as String?),
//         replyToId: doc['replyToId'] as String?,
//         editOfId: doc['editOfId'] as String?,
//         status: ChatMessageStatus.sent,
//       );

//   ChatMessageType _mapType(String? type) => switch (type) {
//         'audio' => ChatMessageType.audio,
//         'image' => ChatMessageType.image,
//         'file' => ChatMessageType.file,
//         _ => ChatMessageType.text,
//       };

//   ChatRoom _toRoom(Map<String, dynamic> doc, String id) => ChatRoom(
//         id: id,
//         name: doc['name'] ?? '',
//         avatarUrl: doc['avatarUrl'] as String?,
//         isDirect: doc['isDirect'] ?? false,
//         unreadCount: (doc['unreadCounts'] as Map<String, dynamic>?)?[currentUserId] as int? ?? 0,
//         lastActivity: (doc['lastActivity'] as Timestamp?)?.toDate(),
//         lastMessage: doc['lastMessage'] != null
//             ? _toMessage(
//                 doc['lastMessage'] as Map<String, dynamic>,
//                 doc['lastMessage']['id'] ?? '',
//               )
//             : null,
//       );

//   // ── Lifecycle ──────────────────────────────────────────

//   @override
//   Future<bool> init() async {
//     // Firebase initializes via FlutterFire — nothing to do here
//     chatLog('[FirebaseChatProvider] init');
//     return true;
//   }

//   @override
//   Future<void> dispose() async {
//     chatLog('[FirebaseChatProvider] dispose');
//     // Firestore streams auto-cancel when listeners are removed
//   }

//   // ── Rooms ──────────────────────────────────────────────

//   @override
//   List<ChatRoom> getRooms() {
//     // Firebase is async-only — return cached value or empty
//     // Use roomsStream() for reactive updates
//     chatLog('[FirebaseChatProvider] getRooms: use roomsStream() for live data');
//     return [];
//   }

//   @override
//   Future<String?> getOrCreateRoom({
//     required String userId,
//     required String displayName,
//   }) async {
//     try {
//       // Check if DM room already exists between currentUserId and userId
//       final existing = await _rooms
//           .where('isDirect', isEqualTo: true)
//           .where('members', arrayContains: currentUserId)
//           .get();

//       for (final doc in existing.docs) {
//         final members = List<String>.from(
//           (doc.data() as Map<String, dynamic>)['members'] ?? [],
//         );
//         if (members.contains(userId)) {
//           chatLog('[FirebaseChatProvider] reusing room: ${doc.id}');
//           return doc.id;
//         }
//       }

//       // Create new DM room
//       final ref = await _rooms.add({
//         'name': displayName,
//         'isDirect': true,
//         'members': [currentUserId, userId],
//         'createdAt': FieldValue.serverTimestamp(),
//         'lastActivity': FieldValue.serverTimestamp(),
//         'unreadCounts': {currentUserId: 0, userId: 0},
//       });

//       chatLog('[FirebaseChatProvider] created room: ${ref.id}');
//       return ref.id;
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] getOrCreateRoom error: $e');
//       return null;
//     }
//   }

//   @override
//   Future<void> markRoomAsRead(String roomId) async {
//     try {
//       await _rooms.doc(roomId).update({
//         'unreadCounts.$currentUserId': 0,
//       });
//       chatLog('[FirebaseChatProvider] marked as read: $roomId');
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] markRoomAsRead error (non-fatal): $e');
//     }
//   }

//   @override
//   Stream<List<ChatRoom>> roomsStream() {
//     return _rooms
//         .where('members', arrayContains: currentUserId)
//         .orderBy('lastActivity', descending: true)
//         .snapshots()
//         .map((snap) => snap.docs
//             .map((d) => _toRoom(d.data() as Map<String, dynamic>, d.id))
//             .toList());
//   }

//   // ── Messages ───────────────────────────────────────────

//   @override
//   Future<List<ChatMessage>> loadMessages(
//     String roomId, {
//     int limit = 20,
//   }) async {
//     try {
//       final snap = await _messages(roomId)
//           .orderBy('createdAt', descending: true)
//           .limit(limit)
//           .get();

//       return snap.docs
//           .map((d) => _toMessage(d.data() as Map<String, dynamic>, d.id))
//           .toList()
//           .reversed
//           .toList();
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] loadMessages error: $e');
//       return [];
//     }
//   }

//   @override
//   Future<void> loadMoreHistory(String roomId, {int limit = 20}) async {
//     // In Firebase pagination uses startAfterDocument —
//     // the stream handles this automatically via messagesStream()
//     // For manual pagination, track the last document snapshot externally
//     chatLog('[FirebaseChatProvider] loadMoreHistory: use messagesStream() with pagination');
//   }

//   @override
//   Future<String?> sendText(
//     String roomId,
//     String text, {
//     String? replyToId,
//     String? editOfId,
//   }) async {
//     try {
//       if (editOfId != null) {
//         // Edit existing message
//         await _messages(roomId).doc(editOfId).update({
//           'text': text,
//           'editedAt': FieldValue.serverTimestamp(),
//         });
//         return editOfId;
//       }

//       // New message
//       final ref = await _messages(roomId).add({
//         'text': text,
//         'senderId': currentUserId,
//         'type': 'text',
//         'createdAt': FieldValue.serverTimestamp(),
//         if (replyToId != null) 'replyToId': replyToId,
//       });

//       // Update room last activity + increment unread for other members
//       await _updateRoomAfterMessage(
//         roomId: roomId,
//         text: text,
//         messageId: ref.id,
//       );

//       chatLog('[FirebaseChatProvider] sent text: ${ref.id}');
//       return ref.id;
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] sendText error: $e');
//       return null;
//     }
//   }

//   @override
//   Future<String?> sendAudio(String roomId, String filePath) async {
//     try {
//       // Upload to Firebase Storage
//       final file = File(filePath);
//       final fileName =
//           'audio/${roomId}_${DateTime.now().millisecondsSinceEpoch}.m4a';
//       final uploadTask =
//           await _storage.ref(fileName).putFile(file);
//       final url = await uploadTask.ref.getDownloadURL();

//       // Save message with audio URL
//       final ref = await _messages(roomId).add({
//         'text': '🎵 Voice message',
//         'audioUrl': url,
//         'senderId': currentUserId,
//         'type': 'audio',
//         'createdAt': FieldValue.serverTimestamp(),
//       });

//       await _updateRoomAfterMessage(
//         roomId: roomId,
//         text: '🎵 Voice message',
//         messageId: ref.id,
//       );

//       chatLog('[FirebaseChatProvider] sent audio: ${ref.id}');
//       return ref.id;
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] sendAudio error: $e');
//       return null;
//     }
//   }

//   @override
//   Future<String?> sendEdit(
//     String roomId,
//     String eventId,
//     String newText,
//   ) async {
//     try {
//       await _messages(roomId).doc(eventId).update({
//         'text': newText,
//         'editedAt': FieldValue.serverTimestamp(),
//       });
//       chatLog('[FirebaseChatProvider] edited message: $eventId');
//       return eventId;
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] sendEdit error: $e');
//       return null;
//     }
//   }

//   @override
//   Future<void> deleteMessage(String roomId, String eventId,
//       {String? reason}) async {
//     try {
//       // Soft delete — keep document, mark as deleted
//       await _messages(roomId).doc(eventId).update({
//         'deleted': true,
//         'deletedAt': FieldValue.serverTimestamp(),
//         if (reason != null) 'deleteReason': reason,
//       });
//       chatLog('[FirebaseChatProvider] deleted message: $eventId');
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] deleteMessage error: $e');
//     }
//   }

//   // ── Realtime stream ────────────────────────────────────

//   @override
//   Stream<List<ChatMessage>> messagesStream(String roomId) {
//     return _messages(roomId)
//         .where('deleted', isEqualTo: false)
//         .orderBy('createdAt')
//         .snapshots()
//         .map((snap) => snap.docs
//             .map((d) => _toMessage(d.data() as Map<String, dynamic>, d.id))
//             .toList());
//   }

//   // ── Private helpers ────────────────────────────────────

//   Future<void> _updateRoomAfterMessage({
//     required String roomId,
//     required String text,
//     required String messageId,
//   }) async {
//     try {
//       // Get room members to increment their unread counts
//       final roomDoc = await _rooms.doc(roomId).get();
//       final members = List<String>.from(
//         (roomDoc.data() as Map<String, dynamic>?)?['members'] ?? [],
//       );

//       // Build unread increment for everyone except the sender
//       final unreadUpdate = <String, dynamic>{};
//       for (final member in members) {
//         if (member != currentUserId) {
//           unreadUpdate['unreadCounts.$member'] = FieldValue.increment(1);
//         }
//       }

//       await _rooms.doc(roomId).update({
//         'lastActivity': FieldValue.serverTimestamp(),
//         'lastMessage': {
//           'id': messageId,
//           'text': text,
//           'senderId': currentUserId,
//           'createdAt': FieldValue.serverTimestamp(),
//         },
//         ...unreadUpdate,
//       });
//     } catch (e) {
//       chatLog('[FirebaseChatProvider] _updateRoomAfterMessage error: $e');
//     }
//   }
// }