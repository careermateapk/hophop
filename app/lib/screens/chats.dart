import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class ChatsTab extends StatefulWidget {
  const ChatsTab({super.key});
  @override
  State<ChatsTab> createState() => ChatsTabState();
}

class ChatsTabState extends State<ChatsTab> {
  Key k = UniqueKey();
  void reload() => setState(() => k = UniqueKey());

  Future<List<Map<String, dynamic>>> _load() async {
    final r = await Api.get('/trips');
    final out = <Map<String, dynamic>>[];
    for (final e in (r['upcoming'] as List)) {
      final ride = Map<String, dynamic>.from(e['ride']);
      final route = ride['kind'] == 'commute' ? '${shortPlace(ride['fromName'])} → ${shortPlace(ride['toName'])}' : '${ride['fromCity']} → ${ride['toCity']}';
      if (e['role'] == 'passenger') {
        out.add({'id': e['booking']['id'], 'name': e['driver']['name'], 'photo': e['driver']['photo'], 'sub': '${t('Driver')} · $route', 'date': e['date'], 'time': ride['time']});
      } else {
        for (final b in (e['bookings'] as List)) {
          if (b['status'] != 'confirmed' && b['status'] != 'pending') continue;
          out.add({'id': b['id'], 'name': b['passenger']['name'], 'photo': b['passenger']['photo'], 'sub': '${t('Passenger')} · $route', 'date': e['date'], 'time': ride['time']});
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Chats')), automaticallyImplyLeading: false),
      body: Loader<List<Map<String, dynamic>>>(
        key: k,
        load: _load,
        builder: (context, list, reload) {
          if (list.isEmpty) {
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(children: [
                const SizedBox(height: 60),
                EmptyView(icon: Icons.chat_bubble_outline_rounded, title: t('No chats yet'), body: t('You can chat with your driver or passengers after a booking.')),
              ]),
            );
          }
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(indent: 76),
              itemBuilder: (c, i) {
                final x = list[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: Avatar(photo: x['photo'] as String?, name: x['name'] as String, size: 46),
                  title: Text(x['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${x['sub']}\n${niceDate(x['date'] as String)}, ${niceTime(x['time'] as String?)}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  isThreeLine: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(bookingId: x['id'] as String, name: x['name'] as String, photo: x['photo'] as String?))),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String bookingId;
  final String name;
  final String? photo;
  const ChatScreen({super.key, required this.bookingId, required this.name, this.photo});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final msgs = <Map<String, dynamic>>[];
  final ctl = TextEditingController();
  final scroll = ScrollController();
  Timer? timer;
  bool open = true;
  bool loading = true;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    _poll();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
    Api.post('/notifications/read', {'go': 'chat:${widget.bookingId}'}).then((_) => Session.i.refresh()).catchError((_) {});
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    try {
      final after = msgs.isEmpty ? '' : msgs.last['at'] as String;
      final r = await Api.get('/bookings/${widget.bookingId}/messages?after=${Uri.encodeQueryComponent(after)}');
      final list = List<Map<String, dynamic>>.from((r['messages'] as List).map((e) => Map<String, dynamic>.from(e)));
      if (!mounted) return;
      setState(() {
        for (final m in list) {
          if (!msgs.any((x) => x['id'] == m['id'])) msgs.add(m);
        }
        open = r['open'] == true;
        loading = false;
      });
      if (list.isNotEmpty) _toEnd();
    } catch (_) {
      if (mounted) setState(() => loading = false);
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });

  Future<void> _send([String? quick]) async {
    final text = (quick ?? ctl.text).trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      final r = await Api.post('/bookings/${widget.bookingId}/messages', {'text': text});
      if (quick == null) ctl.clear();
      setState(() => msgs.add(Map<String, dynamic>.from(r['message'])));
      _toEnd();
    } catch (e) {
      if (mounted) toast(context, e, error: true);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          Avatar(photo: widget.photo, name: widget.name, size: 38),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.name, overflow: TextOverflow.ellipsis)),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: loading
              ? const LoadingView()
              : msgs.isEmpty
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('Say hello and fix the pickup point.'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted))))
                  : ListView.builder(
                      controller: scroll,
                      padding: const EdgeInsets.all(16),
                      itemCount: msgs.length,
                      itemBuilder: (c, i) {
                        final m = msgs[i];
                        final mine = m['mine'] == true;
                        return Align(
                          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            decoration: BoxDecoration(
                              color: mine ? C.green : Colors.white,
                              border: mine ? null : Border.all(color: const Color(0xFFEAEFEC)),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(18),
                                topRight: const Radius.circular(18),
                                bottomLeft: Radius.circular(mine ? 18 : 6),
                                bottomRight: Radius.circular(mine ? 6 : 18),
                              ),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Align(alignment: Alignment.centerLeft, child: Text(m['text'] as String, style: TextStyle(color: mine ? Colors.white : C.ink, fontSize: 14))),
                              const SizedBox(height: 3),
                              Text(clock(m['at'] as String), style: TextStyle(fontSize: 11, color: mine ? Colors.white70 : C.muted)),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
        if (open) ...[
          SizedBox(
            height: 46,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final q in ["I'm on my way", "I've reached", 'Running 10 min late', 'Where exactly are you?'])
                Padding(padding: const EdgeInsets.only(right: 8, top: 6, bottom: 4), child: SelectChip(t(q), onTap: () => _send(t(q)))),
            ]),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              color: Colors.white,
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: ctl,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: t('Type a message…'),
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: C.field)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: C.field)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: t('Send'),
                  style: IconButton.styleFrom(backgroundColor: C.green, minimumSize: const Size(48, 48)),
                  onPressed: sending ? null : () => _send(),
                  icon: const Icon(Icons.send_rounded, color: Colors.white),
                ),
              ]),
            ),
          ),
        ] else
          SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(16), child: Text(t('This booking is closed, so the chat is closed.'), style: const TextStyle(color: C.muted)))),
      ]),
    );
  }
}
