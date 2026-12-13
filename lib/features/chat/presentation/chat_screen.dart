import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/empty_state.dart';

/// The Chat tab. Private messages are planned (Milestone 2); until then it says so.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: const EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Chat is coming soon',
        text: 'A private place for just the two of you to talk. Until then, send a doodle, a moment or a letter.',
      ),
    );
  }
}
