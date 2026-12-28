import 'package:flutter/material.dart';

import '../i18n.dart';
import '../ui.dart';

/// «بحث» inside the app: one field, the list under it filters as the student
/// types. Nothing is fetched: it searches what the screen already has.
class SearchBox extends StatefulWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: Theme2.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme2.border),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Icon(Icons.search, size: 20, color: Theme2.muted),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: _c,
              onChanged: (v) {
                widget.onChanged(v);
                setState(() {});
              },
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 13.5, color: Theme2.text),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: TextStyle(fontSize: 13.5, color: Theme2.muted),
              ),
            ),
          ),
          if (_c.text.isNotEmpty)
            IconButton(
              tooltip: tr('مسح'),
              icon: Icon(Icons.close, size: 18, color: Theme2.muted),
              onPressed: () {
                _c.clear();
                widget.onChanged('');
                setState(() {});
              },
            ),
        ],
      ),
    );
  }
}
