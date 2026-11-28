import '../../calendar/note_attachment.dart';

/// Web: note attachments are not copied to a filesystem.
final class AttachmentStorage {
  AttachmentStorage._();

  static Future<String> resolvePath(NoteAttachment attachment) async => '';

  static Future<NoteAttachment> importFile({
    required String eventId,
    required String sourcePath,
    required String fileName,
    required String mimeType,
  }) async {
    throw UnsupportedError('Attachments are not stored on web.');
  }

  static Future<void> deleteAttachment(NoteAttachment attachment) async {}

  static Future<void> deleteEventAttachments(String eventId) async {}

  static Future<void> deleteRemovedAttachments({
    required List<NoteAttachment> previous,
    required List<NoteAttachment> current,
  }) async {}
}
