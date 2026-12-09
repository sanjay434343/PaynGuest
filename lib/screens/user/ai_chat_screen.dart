import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/pg_model.dart';
import '../../providers/app_state_provider.dart';
import '../../services/theme_service.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/main_cards.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  static const _channel = MethodChannel('com.paynguest/litert_ai');
  static const _modelUrl =
      'https://huggingface.co/litert-community/LFM2.5-230M/resolve/main/LFM2.5-230M_int4_v0200.litertlm';

  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  static final List<_ChatMessage> _messages = [];

  bool _isDownloading = false;
  bool _isInitializing = false;
  bool _downloadFailed = false;
  double _downloadProgress = 0.0;
  bool _modelReady = false;
  bool _isThinking = false;
  bool _isTyping = false;
  Timer? _typingTimer;

  @override
  void initState() {
    super.initState();
    if (_messages.isEmpty) {
      _addWelcomeMessage();
    }
    _prepareModel();
  }

  void _addWelcomeMessage() {
    final name = _firstName(context.read<AppStateProvider>().userProfile?.name);
    _messages.add(
      _ChatMessage(
        isUser: false,
        text:
            'Hey $name, take a breath — I\'m here to help you find the right PG. Ask me about area, rent, AC, food, or boys/girls stays.',
        timestamp: DateTime.now(),
      ),
    );
  }

  Future<void> _startNewChat() async {
    if (_isThinking || _isTyping) return;
    _typingTimer?.cancel();
    HapticFeedback.selectionClick();
    setState(() {
      _messages.clear();
      _addWelcomeMessage();
    });
    try {
      await _channel.invokeMethod<bool>('resetChat');
    } catch (_) {}
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String _firstName(String? full) {
    final t = (full ?? '').trim();
    if (t.isEmpty) return 'friend';
    return t.split(RegExp(r'\s+')).first;
  }

  Future<void> _prepareModel() async {
    if (mounted) {
      setState(() {
        _downloadFailed = false;
        _isInitializing = true;
      });
    }
    try {
      final path = await _channel.invokeMethod<String>('getModelPath');
      if (path == null || path.isEmpty) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _downloadFailed = true;
          });
        }
        return;
      }

      final file = File(path);
      if (await file.exists() && await file.length() > 0) {
        final ok = await _channel.invokeMethod<bool>('initModel', {
          'path': path,
        });
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _modelReady = ok == true;
            _downloadFailed = ok != true;
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _isInitializing = false;
          _isDownloading = true;
          _downloadProgress = 0.0;
        });
      }

      final partFile = File('$path.part');
      final client = HttpClient();
      try {
        final req = await client.getUrl(Uri.parse(_modelUrl));
        final res = await req.close();
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final total = res.contentLength;
          var received = 0;
          var lastPercent = -1;
          final sink = partFile.openWrite();
          await for (final chunk in res) {
            sink.add(chunk);
            received += chunk.length;
            if (total > 0 && mounted) {
              final pct = ((received * 100) / total).floor();
              if (pct != lastPercent) {
                lastPercent = pct;
                setState(() => _downloadProgress = received / total);
              }
            }
          }
          await sink.close();
          if (await partFile.exists()) {
            await partFile.rename(path);
          }
          if (mounted) {
            setState(() {
              _isDownloading = false;
              _isInitializing = true;
            });
          }
          final ok = await _channel.invokeMethod<bool>('initModel', {
            'path': path,
          });
          if (mounted) {
            setState(() {
              _isInitializing = false;
              _modelReady = ok == true;
              _downloadFailed = ok != true;
            });
          }
        } else {
          if (await partFile.exists()) await partFile.delete();
          if (mounted) {
            setState(() {
              _isDownloading = false;
              _isInitializing = false;
              _downloadFailed = true;
            });
          }
        }
      } finally {
        client.close();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _isInitializing = false;
          _downloadFailed = true;
        });
      }
    }
  }

  bool _isGreetingOrSmallTalk(String query) {
    final q = query.toLowerCase().trim();
    final hasSearchIntent = RegExp(
      r'\b(pg|hostel|room|stay|rent|budget|ac|non-ac|food|meal|boy|boys|girl|girls|men|women|ladies|unisex|near|nearby|around|closest|location|find|search|show|suggest|recommend|cheap|best)\b',
    ).hasMatch(q) || RegExp(r'\d{4,5}').hasMatch(q);
    if (hasSearchIntent) return false;

    return RegExp(
      r'^(hi+|hello+|hey+|hlo|yo|sup|hola|namaste|good\s+(morning|afternoon|evening|night)|how\s+are\s+you|thanks?|thank\s+you|ok(ay)?|bye)\b',
    ).hasMatch(q);
  }

  bool _wantsNearby(String query) {
    final q = query.toLowerCase();
    return q.contains('near') ||
        q.contains('around') ||
        q.contains('closest') ||
        q.contains('my location');
  }

  List<PgModel> _retrieveMatchingPgs(
    String query,
    List<PgModel> all, {
    double? lat,
    double? lng,
  }) {
    final q = query.toLowerCase();
    final wantsAc = q.contains('ac') && !q.contains('non-ac') && !q.contains('non ac');
    final wantsNonAc = q.contains('non-ac') || q.contains('non ac');
    final wantsFood = q.contains('food') || q.contains('meal');
    final wantsBoys = q.contains('boy') || q.contains('men');
    final wantsGirls = q.contains('girl') || q.contains('women') || q.contains('ladies');
    final wantsNearby = _wantsNearby(q);
    final budgetMatch = RegExp(r'(\d{4,5})').firstMatch(q);
    final maxBudget = budgetMatch != null ? int.tryParse(budgetMatch.group(1)!) : null;

    final scored = <(PgModel pg, int score, double dist)>[];
    for (final pg in all) {
      var score = 0;
      if (wantsAc && pg.isAc) score += 3;
      if (wantsNonAc && !pg.isAc) score += 3;
      if (wantsFood && pg.hasFood) score += 3;
      if (wantsBoys && pg.gender.toLowerCase() == 'boys') score += 3;
      if (wantsGirls && pg.gender.toLowerCase() == 'girls') score += 3;
      if (maxBudget != null && pg.rentMin <= maxBudget) score += 3;

      for (final word in q.split(RegExp(r'\s+'))) {
        if (word.length < 3) continue;
        if (pg.name.toLowerCase().contains(word)) score += 3;
        if (pg.city.toLowerCase().contains(word)) score += 3;
        if (pg.address.toLowerCase().contains(word)) score += 2;
        if (pg.features.any((f) => f.toLowerCase().contains(word))) score += 2;
      }

      final dist = (lat != null && lng != null)
          ? pg.distanceKmFrom(lat, lng)
          : 999999.0;

      if (wantsNearby && lat != null && lng != null) {
        if (dist <= 10.0) {
          score += 4;
        } else if (dist <= 25.0) {
          score += 2;
        } else {
          score += 1;
        }
      }

      if (score > 0) scored.add((pg, score, dist));
    }

    scored.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      if (byScore != 0) return byScore;
      return a.$3.compareTo(b.$3);
    });

    if (scored.isNotEmpty) {
      return scored.take(6).map((e) => e.$1).toList();
    }
    return all.take(4).toList();
  }

  void _streamAssistantReply(
    String fullText, {
    List<PgModel> pgs = const [],
  }) {
    _typingTimer?.cancel();
    final tokens = RegExp(r'\S+\s*')
        .allMatches(fullText)
        .map((m) => m.group(0)!)
        .toList();

    if (tokens.isEmpty) {
      setState(() {
        _isThinking = false;
        _isTyping = false;
        _messages.add(
          _ChatMessage(
            isUser: false,
            text: fullText,
            pgs: pgs,
            timestamp: DateTime.now(),
          ),
        );
      });
      _scrollToBottom();
      return;
    }

    final msgIndex = _messages.length;
    final now = DateTime.now();
    setState(() {
      _isThinking = false;
      _isTyping = true;
      _messages.add(_ChatMessage(isUser: false, text: '', timestamp: now));
    });
    _scrollToBottom();

    var cursor = 0;
    final buffer = StringBuffer();
    _typingTimer = Timer.periodic(const Duration(milliseconds: 35), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (cursor < tokens.length) {
        buffer.write(tokens[cursor]);
        cursor++;
        final done = cursor >= tokens.length;
        setState(() {
          _messages[msgIndex] = _ChatMessage(
            isUser: false,
            text: buffer.toString().trimRight(),
            pgs: done ? pgs : const [],
            timestamp: now,
          );
          if (done) _isTyping = false;
        });
        if (done) {
          timer.cancel();
          _scrollToBottom();
        }
      } else {
        timer.cancel();
        setState(() => _isTyping = false);
      }
    });
  }

  Future<void> _send() async {
    if (!_modelReady) return;
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _isThinking || _isTyping) return;

    HapticFeedback.selectionClick();
    _inputCtrl.clear();
    final appState = context.read<AppStateProvider>();
    final name = _firstName(appState.userProfile?.name);

    setState(() {
      _messages.add(
        _ChatMessage(isUser: true, text: text, timestamp: DateTime.now()),
      );
      _isThinking = true;
    });
    _scrollToBottom();

    if (_isGreetingOrSmallTalk(text)) {
      String? greetingReply;
      try {
        greetingReply = await _channel.invokeMethod<String>('generate', {
          'prompt':
              'You are PaynGuest AI, a friendly PG finder assistant. User $name said "$text". '
              'Reply warmly in 1 short sentence like "Hi $name! Hello, what kind of PG are you looking for?" without listing any PGs.',
        });
      } catch (_) {}

      final replyText =
          (greetingReply != null && greetingReply.trim().isNotEmpty)
              ? greetingReply.trim()
              : 'Hi $name! Hello — what kind of PG do you want? Tell me your area, budget, AC/food preference, or ask for nearby stays.';

      if (!mounted) return;
      _streamAssistantReply(replyText);
      return;
    }

    if (_wantsNearby(text) &&
        (appState.currentLat == null || appState.currentLng == null)) {
      await appState.detectCurrentLocation();
    }

    if (appState.pgList.isEmpty) {
      await appState.loadPgsPage();
    }

    final lat = appState.currentLat;
    final lng = appState.currentLng;
    final matches = _retrieveMatchingPgs(
      text,
      appState.pgList,
      lat: lat,
      lng: lng,
    );
    String? nativeReply;
    if (_modelReady) {
      final contextSummary = matches.map((pg) {
        final distLabel = (lat != null && lng != null)
            ? ', ${pg.distanceKmFrom(lat, lng).toStringAsFixed(1)} km away'
            : '';
        return '- ${pg.name} (${pg.city}, ${pg.rentRangeLabel}, ${pg.gender}, ${pg.isAc ? "AC" : "Non-AC"}, ${pg.hasFood ? "Food included" : "No food"}$distLabel)';
      }).join('\n');
      final ragPrompt =
          'You are PaynGuest AI, a calm PG finder assistant. User $name asked: "$text".\n'
          'Matching PGs:\n$contextSummary\n'
          'Reply in 1-2 short, warm sentences recommending these options.';
      try {
        nativeReply = await _channel.invokeMethod<String>('generate', {
          'prompt': ragPrompt,
        });
      } catch (_) {}
    }

    final replyText = (nativeReply != null && nativeReply.trim().isNotEmpty)
        ? nativeReply.trim()
        : (matches.isNotEmpty
            ? (_wantsNearby(text)
                ? 'Here ${matches.length == 1 ? 'is a nearby PG' : 'are ${matches.length} nearby PGs'} near ${appState.currentLocationName}, $name:'
                : 'Here ${matches.length == 1 ? 'is a calm option' : 'are ${matches.length} great options'} I found for you, $name:')
            : 'I couldn\'t find an exact match right now, $name, but try another area or budget and I\'ll check again.');

    if (!mounted) return;
    _streamAssistantReply(replyText, pgs: matches);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  String _formatTime(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgCol = isDark ? const Color(0xFF0F172A) : const Color(0xFFF6F4EC);

    return Scaffold(
      backgroundColor: bgCol,
      appBar: AppBar(
        backgroundColor: bgCol,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: ThemeService.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                size: 20,
                color: ThemeService.onPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'LFM2.5-230M',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: _modelReady
                            ? Colors.green.shade600
                            : ThemeService.onPrimary.withValues(alpha: 0.5),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _modelReady
                              ? Colors.green.shade500
                              : (_downloadFailed
                                  ? Colors.redAccent
                                  : Colors.orange),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _isDownloading
                            ? 'Downloading ${(_downloadProgress * 100).toInt()}%'
                            : (_modelReady
                                ? 'Online'
                                : (_downloadFailed ? 'Offline' : 'Loading...')),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: (_modelReady && !_isThinking && !_isTyping)
                  ? _startNewChat
                  : null,
              style: TextButton.styleFrom(
                backgroundColor: ThemeService.primary.withValues(alpha: 0.35),
                foregroundColor:
                    isDark ? Colors.white : ThemeService.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
              ),
              child: const Text(
                'New +',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  if (!_modelReady)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: ThemeService.primary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _downloadFailed
                                    ? Icons.error_outline_rounded
                                    : Icons.downloading_rounded,
                                size: 18,
                                color: _downloadFailed
                                    ? Colors.redAccent
                                    : ThemeService.onPrimary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _isDownloading
                                      ? 'Model is downloading (${(_downloadProgress * 100).toInt()}%)... Chat will unlock once ready.'
                                      : (_isInitializing
                                          ? 'Preparing LFM2.5 model... Please wait.'
                                          : 'Model download failed. Tap Retry to download.'),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (_downloadFailed)
                                TextButton(
                                  onPressed: _prepareModel,
                                  child: const Text('Retry'),
                                ),
                            ],
                          ),
                          if (_isDownloading || _isInitializing) ...[
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: _isDownloading && _downloadProgress > 0
                                  ? _downloadProgress
                                  : null,
                              minHeight: 4,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ],
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollCtrl,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        (_modelReady &&
                                _messages.length == 1 &&
                                !_isThinking &&
                                !_isTyping)
                            ? 136
                            : 96,
                      ),
                      itemCount: _messages.length + (_isThinking ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (_isThinking && index == _messages.length) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFEAE8E1),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(6),
                                  topRight: Radius.circular(20),
                                  bottomLeft: Radius.circular(20),
                                  bottomRight: Radius.circular(20),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: isDark
                                          ? Colors.white70
                                          : ThemeService.onPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Thinking...',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w500,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        final msg = _messages[index];
                        return Column(
                          crossAxisAlignment: msg.isUser
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 12,
                              ),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width *
                                    (msg.pgs.isNotEmpty ? 0.92 : 0.82),
                              ),
                              decoration: BoxDecoration(
                                color: msg.isUser
                                    ? ThemeService.primary
                                    : (isDark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFEAE8E1)),
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(msg.isUser ? 20 : 6),
                                  topRight:
                                      Radius.circular(msg.isUser ? 6 : 20),
                                  bottomLeft: const Radius.circular(20),
                                  bottomRight: const Radius.circular(20),
                                ),
                                border: msg.isUser
                                    ? null
                                    : Border.all(
                                        color: isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.08)
                                            : Colors.black
                                                .withValues(alpha: 0.05),
                                      ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!msg.isUser) ...[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 13,
                                          color: isDark
                                              ? ThemeService.primary
                                              : ThemeService.onPrimary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'PaynGuest AI',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isDark
                                                ? Colors.white60
                                                : Colors.black45,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                  ],
                                  Text(
                                    msg.text,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.45,
                                      color: msg.isUser
                                          ? ThemeService.onPrimary
                                          : (isDark
                                              ? Colors.white
                                              : Colors.black87),
                                      fontWeight: msg.isUser
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  if (msg.pgs.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      height: 295,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: msg.pgs.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(width: 10),
                                        itemBuilder: (_, i) {
                                          final pg = msg.pgs[i];
                                          return SizedBox(
                                            width: 210,
                                            child: MainCard(
                                              pg: pg,
                                              isCompact: true,
                                              heroTag: 'ai_${pg.id}_$index',
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: msg.isUser
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: Text(
                                      _formatTime(msg.timestamp),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: msg.isUser
                                            ? ThemeService.onPrimary
                                                .withValues(alpha: 0.6)
                                            : (isDark
                                                ? Colors.white38
                                                : Colors.black38),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
              if (_modelReady &&
                  _messages.length == 1 &&
                  !_isThinking &&
                  !_isTyping)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 76,
                  child: SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: 4,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        const suggestions = [
                          'Nearby PGs',
                          'AC PG under 10000',
                          'Boys PG with food',
                          'Girls PG nearby',
                        ];
                        final suggestion = suggestions[i];
                        return ActionChip(
                          label: Text(
                            suggestion,
                            style: const TextStyle(fontSize: 12),
                          ),
                          shape: const StadiumBorder(),
                          onPressed: () {
                            _inputCtrl.text = suggestion;
                            _send();
                          },
                        );
                      },
                    ),
                  ),
                ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B).withValues(alpha: 0.92)
                            : Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputCtrl,
                              enabled:
                                  _modelReady && !_isThinking && !_isTyping,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _send(),
                              decoration: InputDecoration(
                                hintText: _modelReady
                                    ? 'Type a message...'
                                    : (_downloadFailed
                                        ? 'Model unavailable. Tap Retry above.'
                                        : 'Model is downloading... Please wait'),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: (_modelReady && !_isThinking && !_isTyping)
                                ? ThemeService.primary
                                : ThemeService.primary.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: (_modelReady && !_isThinking && !_isTyping)
                                  ? _send
                                  : null,
                              child: const Padding(
                                padding: EdgeInsets.all(11),
                                child: Icon(
                                  Icons.send_rounded,
                                  size: 19,
                                  color: ThemeService.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}

class _ChatMessage {
  const _ChatMessage({
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.pgs = const [],
  });

  final bool isUser;
  final String text;
  final DateTime timestamp;
  final List<PgModel> pgs;
}

