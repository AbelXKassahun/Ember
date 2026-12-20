import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'kit.dart';

/// Emoji by group. Plain lists, no package needed.
const emojiGroups = <String, List<String>>{
  'Health': [
    '💧', '🧘', '🤸', '🚶', '🏃', '🏋️', '🚴', '🏊', '🧗', '⛹️', '🥗', '🍎', '🥦', '🥕', '🍌', '🫐', '🥑', '🍳',
    '💊', '🦷', '🛏️', '😴', '🫁', '🧴', '🧼', '🚿', '💆', '🩺', '❤️', '🧠', '👀', '🦶', '💪', '🥛', '🍵', '🫖',
  ],
  'Mind': [
    '📚', '📖', '✍️', '📝', '🎓', '💡', '🎯', '🗣️', '🌐', '🎧', '🎸', '🎹', '🥁', '🎻', '🎨', '📷', '🎬', '🧩',
    '♟️', '🙏', '🕯️', '🌱', '🌞', '🌙', '⭐', '✨', '🔥', '🏆', '🥇', '🧭', '🔭', '🧪', '📓', '🖋️', '🤔', '🧘‍♀️',
  ],
  'Work': [
    '💻', '🧑‍💻', '📞', '✉️', '📧', '📅', '🗂️', '📊', '📈', '💰', '💵', '🏦', '🧾', '💳', '🛒', '📦', '🔧', '🛠️',
    '🚀', '📌', '📎', '✂️', '🖊️', '🗒️', '📋', '🖨️', '⌨️', '🖥️', '📱', '🔋', '🔑', '🗝️', '🤝', '📣', '🧮', '⏱️',
  ],
  'Home': [
    '🧹', '🧺', '🍽️', '🛁', '🪴', '🌿', '🐶', '🐱', '🐾', '👶', '💇', '🛍️', '🎁', '🎂', '🎉', '🚗', '✈️', '🚆',
    '🏠', '🧳', '🗑️', '🧽', '🪣', '🧯', '🔌', '💡', '🪥', '👕', '👟', '🧥', '🌻', '🥘', '🍞', '☕', '🍕', '🎈',
  ],
  'Quit': [
    '📵', '🚭', '🍺', '🍷', '🍬', '🍫', '🍔', '🍟', '🥤', '🎮', '📺', '🛑', '⏰', '⌛', '🚫', '🙅', '🤐', '💸',
  ],
  'Fun': [
    '😀', '😊', '😎', '🥳', '🤩', '😌', '🙂', '😤', '💯', '✅', '⚡', '🌈', '☀️', '🌧️', '❄️', '🔔', '💤', '🎵',
    '⚽', '🏀', '🎾', '🏐', '🥊', '🎳', '🏕️', '⛰️', '🌊', '🏖️', '🎣', '🛹', '🧁', '🍓', '🍉', '🌮', '🍜', '🍣',
  ],
};

/// Opens the emoji picker. Returns the chosen emoji, or null.
Future<String?> pickEmoji(BuildContext context, {required String current}) {
  // Drop focus first, or the keyboard jumps back up when the sheet closes.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: C.bg,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _EmojiSheet(current: current),
  );
}

class _EmojiSheet extends StatefulWidget {
  final String current;
  const _EmojiSheet({required this.current});

  @override
  State<_EmojiSheet> createState() => _EmojiSheetState();
}

class _EmojiSheetState extends State<_EmojiSheet> {
  String group = emojiGroups.keys.first;
  final _own = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Open on the group that holds the current emoji.
    for (final e in emojiGroups.entries) {
      if (e.value.contains(widget.current)) {
        group = e.key;
        break;
      }
    }
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _useOwn() {
    final t = _own.text.trim();
    if (t.isEmpty) return;
    Navigator.pop(context, t.characters.first);
  }

  @override
  Widget build(BuildContext context) {
    final list = emojiGroups[group]!;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + inset),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Pick an emoji', style: T.h2),
        const SizedBox(height: 14),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final g in emojiGroups.keys)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Chip2(g, on: g == group, onTap: () => setState(() => group = g)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 300,
          child: GridView.builder(
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, mainAxisSpacing: 8, crossAxisSpacing: 8),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final o = list[i];
              return Pressable(
                scale: .8,
                onTap: () => Navigator.pop(context, o),
                child: EmojiTile(o, bg: o == widget.current ? C.peach : C.card, size: 48),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Any emoji from the keyboard.
        Row(children: [
          Expanded(
            child: Field(_own, hint: 'Or type any emoji', onSubmitted: (_) => _useOwn()),
          ),
          const SizedBox(width: 10),
          RoundIconButton(Icons.check_rounded, onTap: _useOwn, bg: C.orange, fg: C.onOrange, size: 50),
        ]),
      ]),
    );
  }
}
