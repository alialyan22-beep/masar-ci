import 'package:youtube_explode_dart/youtube_explode_dart.dart';

Future<void> main(List<String> args) async {
  final id = args.isEmpty ? 'Q6UPP5S8nqw' : args.first;
  final yt = YoutubeExplode();
  try {
    final v = await yt.videos.get(VideoId(id));
    print('VIDEO ok: ${v.title} | ${v.duration}');
  } catch (e) {
    print('VIDEO FAIL: ${e.runtimeType}: $e');
  }
  try {
    final m = await yt.videos.streamsClient.getManifest(VideoId(id));
    print('MANIFEST ok: muxed=${m.muxed.length} audio=${m.audio.length} video=${m.video.length}');
    final muxed = m.muxed.toList()..sort((a,b)=>b.bitrate.compareTo(a.bitrate));
    if (muxed.isNotEmpty) print('TOP muxed: ${muxed.first.qualityLabel} ${muxed.first.container} ${muxed.first.url}');
  } catch (e) {
    print('MANIFEST FAIL: ${e.runtimeType}: $e');
  } finally {
    yt.close();
  }
}
