import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import '../widgets/shell.dart';
import '../i18n.dart';

class BlogView extends StatelessWidget {
  const BlogView({super.key});

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('المدونة'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Loader(
            errorTitle: tr('مش قادر أحمّل المقالات'),
            load: () => Api.publicGet('/api/public/blogs'),
            builder: (context, d) {
              final blogs = listOf(d['blogs']);
              if (blogs.isEmpty) {
                return MessageView(
                  icon: '📰',
                  title: tr('مفيش مقالات لسه'),
                  detail: tr('هنا هتلاقي مقالات ونصائح المدرس.'),
                );
              }
              return Column(
                children: [
                  for (final b in blogs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: CardBox(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) =>
                                  BlogDetailView(blog: mapOf(b))),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (strOf(mapOf(b)['image']).isNotEmpty)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: RemoteImage(
                                    strOf(mapOf(b)['image']),
                                    height: 62,
                                    width: 62,
                                    corner: 10),
                              ),
                            if (strOf(mapOf(b)['image']).isNotEmpty)
                              const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(strOf(mapOf(b)['title']),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  Text(strOf(mapOf(b)['excerpt']),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12,
                                          height: 1.6,
                                          color: Theme2.muted)),
                                  const SizedBox(height: 4),
                                  Text(
                                      Fmt.shortDay(
                                          strOf(mapOf(b)['createdAt'])),
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: Theme2.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class BlogDetailView extends StatelessWidget {
  const BlogDetailView({super.key, required this.blog});
  final Map<String, dynamic> blog;

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: tr('المقال'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 140),
        children: [
          Text(strOf(blog['title']),
              style: const TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w700, height: 1.5)),
          const SizedBox(height: 6),
          Text(Fmt.shortDay(strOf(blog['createdAt'])),
              style: TextStyle(fontSize: 11, color: Theme2.muted)),
          const SizedBox(height: 12),
          if (strOf(blog['image']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child:
                    RemoteImage(strOf(blog['image']), height: 180, corner: 12),
              ),
            ),
          Text(_plain(strOf(blog['content'])),
              style: const TextStyle(fontSize: 14, height: 1.9)),
        ],
      ),
    );
  }

  String _plain(String html) {
    var s = html;
    s = s.replaceAll(RegExp(r'<br\s*/?>'), '\n');
    s = s.replaceAll(RegExp(r'</p>'), '\n\n');
    s = s.replaceAll(RegExp(r'<[^>]+>'), '');
    s = s.replaceAll('&nbsp;', ' ');
    s = s.replaceAll('&amp;', '&');
    s = s.replaceAll('&lt;', '<');
    s = s.replaceAll('&gt;', '>');
    s = s.replaceAll('&quot;', '"');
    s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return s.trim();
  }
}
