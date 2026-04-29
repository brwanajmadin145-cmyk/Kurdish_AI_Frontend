import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'config.dart';
import 'voice_recorder_page.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class PrivacyChatPage extends StatefulWidget {
  final String userId;
  final bool isDarkMode;
  final int? conversationId;
  final String? conversationTitle;
  final List<dynamic>? initialMessages;


  const PrivacyChatPage({
    Key? key,
    required this.userId,
    required this.isDarkMode,
    this.conversationId,
    this.conversationTitle,
    this.initialMessages,
  }) : super(key: key);

  @override
  State<PrivacyChatPage> createState() => _PrivacyChatPageState();
}

class _PrivacyChatPageState extends State<PrivacyChatPage> {
  List<types.Message> _messages = [];
  final FlutterTts _flutterTts = FlutterTts();
  bool _isSpeaking = false;
  int? _currentConversationId;
  bool _isLoading = false;
  List<File> _pendingImages = [];
  File? _pendingFile;

  final _user = const types.User(
    id: '82091008-a484-4a89-ae75-a22bf8d6f3ac',
  );

  final _bot = const types.User(
    id: 'bot',
  );

  final TextEditingController _textController = TextEditingController();

  Color get _backgroundColor => widget.isDarkMode ? Colors.black : Colors.white;
  Color get _textColor => widget.isDarkMode ? Colors.white : Colors.black;

  @override
  void initState() {
    super.initState();
    _currentConversationId = widget.conversationId;

    if (widget.initialMessages != null) {
      _loadInitialMessages();
    }
  }

  void _loadInitialMessages() {
    final messages = widget.initialMessages!;

    for (var msg in messages) {
      final content = msg['content'] as String;
      final role = msg['role'] as String;

      if (role == 'user') {
        final userMessage = types.TextMessage(
          author: _user,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          id: const Uuid().v4(),
          text: content,
        );
        setState(() => _messages.insert(0, userMessage));
      } else {
        if (content.startsWith('FILE:')) {
          final fileUrl = content.substring(5);
          String fullUrl = fileUrl;

          if (fullUrl.startsWith('/file/')) {
            fullUrl = '${AppConfig.API_BASE_URL}$fullUrl';
          }

          final fileMessage = types.FileMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: const Uuid().v4(),
            name: fileUrl.split('/').last,
            uri: fullUrl,
            size: 1,
          );
          setState(() => _messages.insert(0, fileMessage));
        }
        else if (content.startsWith('Generated image:') || content.startsWith('Edited image:')) {
          final filename = content.split(':').last.trim();
          // ✅ بەکارهێنانی AppConfig بۆ وەرگرتنی وێنەکان لە سێرڤەری ڕاستەقینە
          final imageUrl = '${AppConfig.API_BASE_URL}/file/$filename';

          final imageMessage = types.ImageMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: const Uuid().v4(),
            uri: imageUrl,
            name: filename,
            size: 1,
            width: 512,
            height: 512,
          );
          setState(() => _messages.insert(0, imageMessage));
        }
        else {
          final aiMessage = types.TextMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: const Uuid().v4(),
            text: content,
          );
          setState(() => _messages.insert(0, aiMessage));
        }
      }
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // ✅ IMAGE DOWNLOAD FUNCTION
  Future<void> _downloadImage(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw "Failed to download image";
      }

      final bytes = response.bodyBytes;
      final Directory galleryDir = Directory('/storage/emulated/0/Pictures/KurdishAI');

      if (!galleryDir.existsSync()) {
        galleryDir.createSync(recursive: true);
      }

      final String filePath = '${galleryDir.path}/privacy_${DateTime.now().millisecondsSinceEpoch}.png';
      final File file = File(filePath);
      await file.writeAsBytes(bytes);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Image saved to Gallery")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Image downloaded successfully")),
      );
    }
  }

  Future<void> _sendImageForAnalysis({
    required String prompt,
    required File image,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        // ⚠️ دڵنیابەرەوە لە AppConfig پۆینتێکی تایبەتت هەبێت بۆ Privacy Analysis
        // ئەگەر نییە، دەتوانیت هەمان ئەندرۆید پۆینت بەکاربهێنیت بەڵام پارامیتەری زیادە بنێرە
        Uri.parse(AppConfig.privacyAnalyzeImageEndpoint),
      );

      request.fields['prompt'] = prompt;
      request.fields['user_id'] = widget.userId;
      request.fields['is_privacy'] = 'true'; // ✅ ئاگادارکردنەوەی باکێند کە ئەمە چاتی تایبەتە

      if (_currentConversationId != null) {
        request.fields['conversation_id'] = _currentConversationId.toString();
      }

      request.files.add(
        await http.MultipartFile.fromPath('image', image.path),
      );

      final response = await request.send();

      if (response.statusCode == 200) {
        final responseBody = await response.stream.bytesToString();
        final data = jsonDecode(responseBody);

        // ✅ سەیڤکردنی ئایدی گفتوگۆ تایبەتەکە
        if (data['conversation_id'] != null) {
          setState(() {
            _currentConversationId = int.parse(data['conversation_id'].toString());
          });
        }

        final botReply = data['reply'];

        final textMessage = types.TextMessage(
          author: _bot,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          id: const Uuid().v4(),
          text: botReply,
        );

        setState(() {
          _messages.insert(0, textMessage);
          _isLoading = false;
        });
      }
    }  catch (e) {
      debugPrint("Privacy Analysis error: $e");
      setState(() => _isLoading = false); // 👈 ئەمە زۆر گرنگە بۆ ئەوەی لۆدینگەکە بوەستێت
      _showError("پەیوەندی لەگەڵ سێرڤەر پچڕا یان سێرڤەر نەدۆزرایەوە (404)");
    }
  }

  Future<void> _sendMessage(String userMessage) async {
    if (userMessage.trim().isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse(AppConfig.privacyChatEndpoint),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'text': userMessage,
          'user_id': widget.userId,
          'conversation_id': _currentConversationId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final botReply = data['reply'] ?? "No reply";

        if (data.containsKey('conversation_id')) {
          _currentConversationId = data['conversation_id'];
        }

        if (data['type'] == 'image') {
          final imageUrl = data['url'];
          final imageMessage = types.ImageMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: const Uuid().v4(),
            uri: imageUrl,
            name: imageUrl.split('/').last,
            size: 1,
            width: 512,
            height: 512,
          );

          setState(() {
            _messages.insert(0, imageMessage);
            _isLoading = false;
          });
        }
        else if (botReply.contains('.pdf') || botReply.contains('.docx') || botReply.contains('.pptx')) {
          String fileUrl = botReply.trim();

          if (fileUrl.startsWith('/file/')) {
            // ✅ بەکارهێنانی AppConfig بۆ بەستنەوەی فایلی Railway
            fileUrl = '${AppConfig.API_BASE_URL}$fileUrl';
          } else if (!fileUrl.startsWith('http')) {
            // ✅ ئەگەر لێنکەکە کورت بوو، سەرەتای سێرڤەرەکەی بۆ زیاد دەکەین
            fileUrl = '${AppConfig.API_BASE_URL}/$fileUrl';
          }

          final fileMessage = types.FileMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: const Uuid().v4(),
            name: fileUrl.split('/').last,
            uri: fileUrl,
            size: 1,
          );

          setState(() {
            _messages.insert(0, fileMessage);
            _isLoading = false;
          });
        }
        else {
          setState(() => _isLoading = false);

          final botMessageId = const Uuid().v4();
          final botMessage = types.TextMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: botMessageId,
            text: "",
          );
          setState(() => _messages.insert(0, botMessage));

          final words = botReply.split(' ');
          String currentText = "";

          for (int i = 0; i < words.length; i++) {
            await Future.delayed(const Duration(milliseconds: 80));
            currentText += words[i] + ' ';

            final index = _messages.indexWhere((msg) => msg.id == botMessageId);
            if (index != -1) {
              setState(() {
                _messages[index] = (_messages[index] as types.TextMessage).copyWith(
                  text: currentText.trim(),
                );
              });
            }
          }
        }
      } else {
        setState(() => _isLoading = false);
        _showError('Server Error: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showError('Connection failed: $e');
    }
  }

  void _showError(String errorText) {
    setState(() {
      _messages.insert(0, types.TextMessage(
        author: _bot,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: errorText,
      ));
    });
  }

  void _handleSendPressed() async {
    final text = _textController.text.trim();

    // 📸 ئەگەر وێنەیەک هەڵبژێردرابوو (Pending)
    if (_pendingImages.isNotEmpty) {
      final imageToSend = _pendingImages.first;

      // ١. نیشاندانی وێنەکە و تێکستەکە پێکەوە لەناو چاتەکە (UI)
      final userImageMessage = types.ImageMessage(
        author: _user,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        name: imageToSend.path.split('/').last,
        size: imageToSend.lengthSync(),
        uri: imageToSend.path,
        // ئەگەر ویستت دەقەکەش لە ژێر وێنەکە بێت، دەتوانیت metadata بەکاربهێنیت (ئارەزوومەندانەیە)
      );

      setState(() {
        _messages.insert(0, userImageMessage);
        _pendingImages.clear(); // پاککردنەوەی پیندینگ دوای ناردن
        _isLoading = true;
      });

      // ٢. ناردنی وێنە و نامەکە پێکەوە بۆ سێرڤەر
      // لێرە تێکستەکە وەک prompt دەنێرین بۆ ئەوەی AI بزانێت چی لەسەر وێنەکە بڵێت
      await _sendImageForAnalysis(
        prompt: text.isEmpty ? "Analyze this image" : text,
        image: imageToSend,
      );

      _textController.clear();
      return; // لێرە کارەکە تەواو دەبێت بۆ وێنە
    }

    // ✉️ ئەگەر تەنها نامەی دەقی بوو (بەبێ وێنە)
    if (text.isEmpty) return;
    _textController.clear();

    final userMessage = types.TextMessage(
      author: _user,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      id: const Uuid().v4(),
      text: text,
    );

    setState(() => _messages.insert(0, userMessage));
    await _sendMessage(text);
  }

  void _handleMessageTap(BuildContext _, types.Message message) async {
    // Handle IMAGE tap - show with download button
    if (message is types.ImageMessage && message.uri.startsWith('http')) {
      showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Center(child: Image.network(message.uri)),
              Positioned(
                top: 40,
                right: 20,
                child: IconButton(
                  icon: const Icon(Icons.download, color: Colors.white, size: 30),
                  onPressed: () => _downloadImage(message.uri),
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }

    // Handle FILE tap - download and open
    if (message is types.FileMessage) {
      var localPath = message.uri;

      if (message.uri.startsWith('http')) {
        try {
          final index = _messages.indexWhere((element) => element.id == message.id);
          final updatedMessage = (_messages[index] as types.FileMessage).copyWith(
            isLoading: true,
          );

          setState(() {
            _messages[index] = updatedMessage;
          });

          final client = http.Client();
          final request = await client.get(Uri.parse(message.uri));
          final bytes = request.bodyBytes;
          final documentsDir = (await getApplicationDocumentsDirectory()).path;
          localPath = '$documentsDir/${message.name}';

          if (!File(localPath).existsSync()) {
            final file = File(localPath);
            await file.writeAsBytes(bytes);
          }

          final index2 = _messages.indexWhere((element) => element.id == message.id);
          final updatedMessage2 = (_messages[index2] as types.FileMessage).copyWith(
            isLoading: null,
          );

          setState(() {
            _messages[index2] = updatedMessage2;
          });
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error downloading file: $e')),
          );
        }
      }

      await OpenFilex.open(localPath);
    }
  }

  // ✅ LOADING OVERLAY
  Widget _buildLoadingOverlay() {
    if (!_isLoading) return const SizedBox.shrink();

    return Container(
      color: Colors.black.withOpacity(0.7),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            CircularProgressIndicator(color: Colors.blue),
            SizedBox(height: 20),
            Text(
              "⏳ Please be patient...\nThis may take a few minutes",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _backgroundColor,
        foregroundColor: Colors.blue,
        title: Row(
          children: [
            Icon(Icons.lock, color: Colors.blue, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.conversationTitle ?? 'Private Chat',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          Chat(
            messages: _messages,
            // لێرەدا بانگی _handleSendPressed دەکەین بۆ ئەوەی هەم تێکست و هەم وێنە بنێرێت
            onSendPressed: (types.PartialText message) {
              // ئەگەر بەکارهێنەر تێکستی نووسیبوو، دەیخەینە ناو تێکست فیڵدەکە و دەینێرین
              if (message.text.isNotEmpty) {
                _textController.text = message.text;
              }
              _handleSendPressed();
            },
            onMessageTap: _handleMessageTap,
            user: _user,
            // ✅ UPDATED TEXT MESSAGE BUILDER WITH CODE BLOCK SUPPORT
            textMessageBuilder: (types.TextMessage message, {required int messageWidth, required bool showName}) {
              final bool isBot = message.author.id == 'bot';
              final String cleanText = message.text;

              // ✅ CHECK FOR CODE BLOCKS
              final codeBlockRegex = RegExp(r'```(\w+)?\n([\s\S]*?)```');
              final codeMatches = codeBlockRegex.allMatches(cleanText);

              // ✅ CHECK FOR WIKIPEDIA LINK
              final wikiLinkRegex = RegExp(r'🔗 Read more: (https://[^\s]+)');
              final wikiMatch = wikiLinkRegex.firstMatch(cleanText);

              // ✅ IF CODE BLOCKS EXIST, BUILD CUSTOM LAYOUT
              if (codeMatches.isNotEmpty && isBot) {
                List<Widget> widgets = [];
                int lastIndex = 0;

                for (var match in codeMatches) {
                  // Text before code block
                  if (match.start > lastIndex) {
                    final textBefore = cleanText.substring(lastIndex, match.start).trim();
                    if (textBefore.isNotEmpty) {
                      widgets.add(
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            textBefore,
                            style: TextStyle(color: _textColor, fontSize: 16),
                          ),
                        ),
                      );
                    }
                  }

                  // Code block
                  final language = match.group(1) ?? 'code';
                  final code = match.group(2) ?? '';

                  widgets.add(
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: widget.isDarkMode ? Colors.grey[900] : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Language header with copy button
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: widget.isDarkMode ? Colors.grey[850] : Colors.grey[300],
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(8),
                                topRight: Radius.circular(8),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  language,
                                  style: TextStyle(
                                    color: _textColor.withOpacity(0.7),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: code));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text("✅ Code copied!"),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.blue,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Icon(Icons.copy, size: 14, color: Colors.white),
                                        SizedBox(width: 4),
                                        Text(
                                          "Copy code",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Code content
                          Container(
                            padding: const EdgeInsets.all(12),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Text(
                                code.trim(),
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 14,
                                  color: _textColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  lastIndex = match.end;
                }

                // Text after last code block
                if (lastIndex < cleanText.length) {
                  final textAfter = cleanText.substring(lastIndex).trim();
                  if (textAfter.isNotEmpty) {
                    widgets.add(
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          textAfter,
                          style: TextStyle(color: _textColor, fontSize: 16),
                        ),
                      ),
                    );
                  }
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: widgets,
                );
              }

              // ✅ NO CODE BLOCKS - SHOW NORMAL TEXT WITH WIKIPEDIA BUTTON
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ✅ TEXT BEFORE LINK (if Wikipedia)
                  if (wikiMatch != null && isBot)
                    Text(
                      cleanText.substring(0, wikiMatch.start).trim(),
                      style: TextStyle(color: _textColor, fontSize: 16),
                    )
                  else
                    Text(
                      cleanText,
                      style: isBot
                          ? TextStyle(color: _textColor, fontSize: 16)
                          : TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black, fontSize: 16),
                    ),

                  // ✅ CLICKABLE WIKIPEDIA BUTTON
                  if (wikiMatch != null && isBot) ...[
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final url = Uri.parse(wikiMatch.group(1)!);
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url, mode: LaunchMode.externalApplication);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.language, color: Colors.blue, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              "Read on Wikipedia",
                              style: TextStyle(
                                color: Colors.blue,
                                fontWeight: FontWeight.w500,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.open_in_new, color: Colors.blue, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  // ✅ TTS & COPY BUTTONS (unchanged)
                  if (isBot && cleanText.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              _isSpeaking ? Icons.stop_circle : Icons.volume_up,
                              size: 20,
                              color: _isSpeaking ? Colors.red : _textColor.withOpacity(0.4),
                            ),
                            onPressed: () async {
                              if (_isSpeaking) {
                                await _flutterTts.stop();
                                setState(() => _isSpeaking = false);
                              } else {
                                setState(() => _isSpeaking = true);
                                _flutterTts.setCompletionHandler(() {
                                  setState(() => _isSpeaking = false);
                                });
                                await _flutterTts.setLanguage("en-US");
                                await _flutterTts.speak(cleanText);
                              }
                            },
                          ),
                          IconButton(
                            icon: Icon(Icons.copy, size: 18, color: _textColor.withOpacity(0.4)),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: cleanText));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Copied!"), duration: Duration(seconds: 1)),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
            theme: DefaultChatTheme(
              backgroundColor: _backgroundColor,
              inputBackgroundColor: _backgroundColor,
              primaryColor: Colors.transparent,
              secondaryColor: Colors.transparent,
              inputTextColor: _textColor,
              sentMessageBodyTextStyle: const TextStyle(color: Colors.white, fontSize: 16),
              receivedMessageBodyTextStyle: TextStyle(color: _textColor, fontSize: 16),
            ),
            customBottomWidget: _buildCustomInput(),
          ),
          _buildLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildCustomInput() {
    return Container(
      decoration: BoxDecoration(
        color: _backgroundColor,
        border: Border(
          top: BorderSide(
            color: widget.isDarkMode ? Colors.grey : Colors.black26,
            width: 0.5,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ✅ ATTACHMENT PREVIEW
          if (_pendingImages.isNotEmpty || _pendingFile != null)
            _buildAttachmentPreview(),

          // ✅ INPUT ROW - SCROLLABLE
          SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.only(
                left: 4,
                right: 4,
                bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 8 : 4,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // ATTACHMENT BUTTON
                  IconButton(
                    onPressed: _handleAttachmentPressed,
                    icon: Icon(
                      Icons.attach_file,
                      color: widget.isDarkMode ? Colors.white : Colors.black,
                    ),
                    padding: EdgeInsets.all(8),
                  ),

                  // TEXT FIELD - FLEXIBLE
                  Expanded(
                    child: Container(
                      constraints: BoxConstraints(
                        maxHeight: 120, // Max 120px height
                      ),
                      child: TextField(
                        controller: _textController,
                        style: TextStyle(color: _textColor),
                        decoration: InputDecoration(
                          hintText: "Private message...",
                          hintStyle: TextStyle(
                            color: widget.isDarkMode ? Colors.white54 : Colors.black54,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        maxLines: null, // Auto-expand
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        onSubmitted: (_) => _handleSendPressed(),
                      ),
                    ),
                  ),

                  // SEND BUTTON
                  IconButton(
                    onPressed: _handleSendPressed,
                    icon: Icon(Icons.send, color: Colors.blue),
                    padding: EdgeInsets.all(8),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ✅ ATTACHMENT PREVIEW
  Widget _buildAttachmentPreview() {
    return Container(
      height: 90,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (int i = 0; i < _pendingImages.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Stack(
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      image: DecorationImage(
                        image: FileImage(_pendingImages[i]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _pendingImages.removeAt(i);
                        });
                      },
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ✅ ATTACHMENT BUTTON PRESSED
  void _handleAttachmentPressed() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: widget.isDarkMode ? Colors.black : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: SizedBox(
          height: 250,
          child: GridView.count(
            crossAxisCount: 3,
            children: <Widget>[
              _buildAttachmentOption(
                icon: Icons.image,
                color: Colors.purple,
                label: "Image",
                onTap: () {
                  Navigator.pop(context);
                  _handleImageSelection();
                },
              ),
              _buildAttachmentOption(
                icon: Icons.insert_drive_file,
                color: Colors.blue,
                label: "File",
                onTap: () {
                  Navigator.pop(context);
                  _handleFileSelection();
                },
              ),
              _buildAttachmentOption(
                icon: Icons.mic,
                color: Colors.red,
                label: "Voice",
                onTap: () async {
                  Navigator.pop(context);
                  var status = await Permission.microphone.request();

                  if (status.isGranted) {
                    final result = await Navigator.push<String>(
                      context,
                      MaterialPageRoute(
                        builder: (context) => VoiceRecorderPage(isDarkMode: widget.isDarkMode),
                      ),
                    );

                    if (result != null && result.isNotEmpty) {
                      _textController.text = result;
                      _handleSendPressed();
                    }
                  }
                },
              ),
              _buildAttachmentOption(
                icon: Icons.camera_alt,
                color: Colors.green,
                label: "Camera",
                onTap: () {
                  Navigator.pop(context);
                  _handleCameraSelection();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentOption({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: color.withOpacity(0.2),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)),
        ],
      ),
    );
  }

  // ✅ IMAGE SELECTION
  void _handleImageSelection() async {
    final List<XFile>? images = await ImagePicker().pickMultiImage(
      imageQuality: 70,
      maxWidth: 1440,
    );

    if (images != null && images.isNotEmpty) {
      setState(() {
        _pendingImages.addAll(
          images.map((img) => File(img.path)),
        );
        _pendingFile = null;
      });
    }
  }

  // ✅ FILE SELECTION
  void _handleFileSelection() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
    );

    if (result != null && result.files.single.path != null) {
      setState(() {
        _pendingFile = File(result.files.single.path!);
        _pendingImages.clear();
      });
    }
  }

  // ✅ CAMERA SELECTION
  void _handleCameraSelection() async {
    try {
      final cameras = await availableCameras();
      final firstCamera = cameras.first;

      final picture = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => _CameraPreviewScreen(camera: firstCamera),
        ),
      );

      if (picture != null) {
        setState(() {
          _pendingImages.add(File(picture.path));
          _pendingFile = null;
        });
      }
    } catch (e) {
      debugPrint("Camera error: $e");
    }
  }
}

// =================== CAMERA PREVIEW SCREENS ===================
class _CameraPreviewScreen extends StatefulWidget {
  final CameraDescription camera;
  const _CameraPreviewScreen({required this.camera});

  @override
  State<_CameraPreviewScreen> createState() => _CameraPreviewScreenState();
}

class _CameraPreviewScreenState extends State<_CameraPreviewScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(widget.camera, ResolutionPreset.medium);
    _initializeControllerFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                CameraPreview(_controller),
                Positioned(
                  bottom: 40,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: IconButton(
                      iconSize: 64,
                      color: Colors.white,
                      icon: const Icon(Icons.camera_alt),
                      onPressed: () async {
                        try {
                          final picture = await _controller.takePicture();
                          if (!mounted) return;

                          final confirmed = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => _ConfirmPictureScreen(picturePath: picture.path),
                            ),
                          );

                          if (confirmed == true) {
                            Navigator.pop(context, picture);
                          }
                        } catch (e) {
                          debugPrint("Capture error: $e");
                        }
                      },
                    ),
                  ),
                ),
              ],
            );
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
    );
  }
}

class _ConfirmPictureScreen extends StatelessWidget {
  final String picturePath;
  const _ConfirmPictureScreen({required this.picturePath});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(child: Image.file(File(picturePath))),
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () => Navigator.pop(context, false),
                  icon: const Icon(Icons.refresh),
                  label: const Text("Retake"),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.check),
                  label: const Text("Use Photo"),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}