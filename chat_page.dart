import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:camera/camera.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login_page.dart';
import 'package:flutter/services.dart';
import 'voice_recorder_page.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'conversations_page.dart';
import 'images_page.dart';
import 'files_page.dart';
import 'feedback_page.dart';
import 'config.dart';
import 'dart:async';
import 'privacy_setup_page.dart';
import 'privacy_password_entry_page.dart';
import 'privacy_home_page.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';



class ChatPage extends StatefulWidget {
  final String userId; // 👈 ADD THIS


  const ChatPage({super.key, required this.userId}); // 👈 ADD required this.userId

  @override
  State<ChatPage> createState() => _ChatPageState();
}




class _ChatPageState extends State<ChatPage> {

  late String _userId; // 👈 ADD THIS LINE
  int? _currentConversationId; // 👈 ADD THIS

  List<types.Message> _messages = [];
  String _typingText = "";
  bool _isTyping = false;
  final _user = const types.User(
    id: '82091008-a484-4a89-ae75-a22bf8d6f3ac',
    imageUrl: 'asset:assets/images/img.png',
  );



  bool _isSpeaking = false;
  final FlutterTts _flutterTts = FlutterTts();
  bool _isLoading = false;
  List<File> _pendingImages = [];
  File? _pendingFile;
  final TextEditingController _textController = TextEditingController();
  bool _isDarkMode = true;
  Color get _backgroundColor => _isDarkMode ? Colors.black : Colors.white;
  Color get _textColor => _isDarkMode ? Colors.white : Colors.black;
  Color get _iconColor => _isDarkMode ? Colors.white : Colors.black;
  Color get _bubbleColor => _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!;


  Widget _buildLoadingOverlay() {
    if (!_isLoading) return const SizedBox.shrink();

    return Container(
      color: Colors.black.withOpacity(0.7),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            CircularProgressIndicator(color: Colors.white),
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
  void initState() {
    super.initState();
    _userId = widget.userId;
    debugPrint("✅ User ID loaded: $_userId");
    _loadTheme();
    initializeDateFormatting().then((_) => _loadMessages());
  }


  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? true;
    });
  }

  Future<void> _saveTheme(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', value);
  }

  Future<void> _downloadImage(String url) async {
    try {

      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200) {
        throw "Failed to download image";
      }

      final bytes = response.bodyBytes;


      final Directory galleryDir =
      Directory('/storage/emulated/0/Pictures/KurdishAI');

      if (!galleryDir.existsSync()) {
        galleryDir.createSync(recursive: true);
      }


      final String filePath =
          '${galleryDir.path}/kurdish_ai_${DateTime.now().millisecondsSinceEpoch}.png';


      final File file = File(filePath);
      await file.writeAsBytes(bytes);


      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Image saved to Gallery")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("✅ Image downloaded successfully"),
          duration: Duration(seconds: 5),
        ),
      );
    }
  }





  @override
  Widget build(BuildContext context) =>
      Scaffold(
        appBar: AppBar(
          backgroundColor: _backgroundColor,
          centerTitle: true,
          title: Text(
            "Kurdish AI",
            style: TextStyle(fontSize: 24),
          ),
          foregroundColor: _textColor,
        ),
        drawer: Drawer(
          backgroundColor: _backgroundColor,
          child: ListView(
            children: [
              DrawerHeader(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [

                    // 🔹 LEFT SIDE: YOUR IMAGE (UNCHANGED)
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 35,
                          backgroundImage: AssetImage("assets/images/img.png"),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          "Kurdish AI",
                          style: TextStyle(
                            color: _textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),



                  ],
                ),
              ),


              ListTile(
                leading: Icon(
                  _isDarkMode ? Icons.dark_mode : Icons.light_mode,
                  color: _iconColor,
                  size: 30,
                ),
                title: Text(
                  _isDarkMode ? "Dark Mode" : "Light Mode",
                  style: TextStyle(fontSize: 20, color: _textColor),
                ),
                trailing: Switch(
                  value: _isDarkMode,
                  onChanged: (value) {
                    setState(() {
                      _isDarkMode = value;
                    });
                    _saveTheme(value);
                  },

                ),
              ),

              ListTile(
                leading: Icon(Icons.rate_review_outlined, size: 30),
                title: Text(
                  "New Chat",
                  style: TextStyle(fontSize: 20, color: _textColor
                  ),
                ),
                trailing: Icon(Icons.arrow_forward_ios),
                onTap: () {
                  setState(() {
                    _messages.clear();
                    _currentConversationId = null;
                  });
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✅ New chat started'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },

              ),
              ListTile(
                leading: Icon(Icons.chat_outlined, size: 30),
                title: Text(
                  "My Conversations",
                  style: TextStyle(fontSize: 20, color: _textColor),
                ),
                trailing: Icon(Icons.arrow_forward_ios),
                onTap: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ConversationsPage(
                        userId: _userId,
                        isDarkMode: _isDarkMode,
                      ),
                    ),
                  );


                  if (result != null && result is Map) {
                    _loadConversationMessages(result);
                  }
                },
              ),
              ListTile(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ImagesPage(
                        userId: _userId,
                        isDarkMode: _isDarkMode,
                      ),
                    ),
                  );
                },
                trailing: Icon(Icons.arrow_forward_ios),
                title: Text(
                  "Images",
                  style: TextStyle(fontSize: 20, color: _textColor),
                ),
                leading: Icon(Icons.image_outlined, size: 30),
              ),
              ListTile(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => FilesPage(
                        userId: _userId,
                        isDarkMode: _isDarkMode,
                      ),
                    ),
                  );
                },
                trailing: Icon(Icons.arrow_forward_ios),
                title: Text(
                  "PDF",
                  style: TextStyle(fontSize: 20, color: _textColor),
                ),
                leading: Icon(Icons.picture_as_pdf, size: 30),
              ),
              // 🔒 MY PRIVACY - ADD THIS NEW SECTION
              ListTile(
                leading: Icon(Icons.lock, size: 30),
                title: Text(
                  "My Privacy",
                  style: TextStyle(fontSize: 20, color: _textColor),
                ),
                trailing: Icon(Icons.arrow_forward_ios),
                onTap: () async {
                  Navigator.pop(context); // Close drawer

                  // Check if user has set up privacy password
                  final response = await http.get(
                    Uri.parse(AppConfig.privacyCheckEndpoint(_userId)),
                  );

                  final data = jsonDecode(response.body);
                  final hasPassword = data['has_password'] as bool;

                  if (hasPassword) {
                    // Show password entry screen
                    final password = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PrivacyPasswordEntryPage(
                          userId: _userId,
                          isDarkMode: _isDarkMode,
                        ),
                      ),
                    );

                    if (password != null) {

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PrivacyHomePage(
                            userId: _userId,
                            isDarkMode: _isDarkMode,
                          ),
                        ),
                      );
                    }
                  } else {

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PrivacySetupPage(
                          userId: _userId,
                          isDarkMode: _isDarkMode,
                        ),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.feedback_outlined, size: 30),
                title: Text(
                  "Feedback",
                  style: TextStyle(fontSize: 20, color: _textColor),
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => FeedbackPage(
                        userId: _userId,
                        isDarkMode: _isDarkMode,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.logout, color: Colors.red),
                title: Text('Logout', style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(context);

                  await FirebaseAuth.instance.signOut();

                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  );
                },
              ),

              ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.orange, size: 30),
                title: Text(
                  "Reset Account",
                  style: TextStyle(fontSize: 20, color: Colors.orange),
                ),
                trailing: const Icon(Icons.arrow_forward_ios),
                onTap: () {
                  Navigator.pop(context);
                  _showResetAccountDialog();
                },
              ),


            ],
          ),
        ),


        backgroundColor: Colors.black, // Full black background
        body: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: Chat(
                    messages: _messages,
                    onAttachmentPressed: _handleAttachmentPressed,
                    onMessageTap: _handleMessageTap,
                    onPreviewDataFetched: _handlePreviewDataFetched,
                    onSendPressed: _handleSendPressed,
                    showUserAvatars: true,
                    showUserNames: true,
                    user: _user,

                    textMessageBuilder: (textMessage, {required messageWidth, required showName}) {
                      return _buildCustomTextMessage(textMessage, messageWidth);
                    },

                    theme: DefaultChatTheme(
                      backgroundColor: _backgroundColor,
                      inputBackgroundColor: _backgroundColor,

                      // 🔥 TRANSPARENT BUBBLES - NO BACKGROUND!
                      primaryColor: Colors.transparent,
                      secondaryColor: Colors.transparent,
                      inputTextColor: _textColor,
                      userAvatarNameColors: [Colors.white, Colors.grey],
                      sentMessageBodyTextStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                      ),
                      receivedMessageBodyTextStyle: TextStyle(
                        color: _isDarkMode ? Colors.white : Colors.black,
                        fontSize: 16,
                      ),
                      messageBorderRadius: 18.0,
                      sentMessageDocumentIconColor: Colors.white,
                      receivedMessageDocumentIconColor: _isDarkMode ? Colors.white : Colors.black,
                    ),
                    customBottomWidget: _buildCustomInput(),
                  ),
                ),
              ],
            ),

            // 🔥 LOADING OVERLAY ON TOP
            _buildLoadingOverlay(),
          ],
        ),

      );

  void _showResetAccountDialog() {
    final backgroundColor = _isDarkMode ? Colors.grey[900]! : Colors.white;
    final textColor = _isDarkMode ? Colors.white : Colors.black;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundColor,
        title: Row(
          children: [
            const Icon(Icons.warning, color: Colors.orange, size: 30),
            const SizedBox(width: 10),
            Text(
              'Reset Account',
              style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to reset your account?\n\n'
              'This will DELETE:\n'
              '• All conversations\n'
              '• All messages\n'
              '• All images\n'
              '• All files\n'
              '• All feedback\n\n'
              '⚠️ This action CANNOT be undone!',
          style: TextStyle(color: textColor, fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: textColor),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);


              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => Center(
                  child: CircularProgressIndicator(color: Colors.orange),
                ),
              );

              try {
                final response = await http.delete(
                  Uri.parse(AppConfig.resetAccountEndpoint(_userId)),
                );



                Navigator.pop(context);

                if (response.statusCode == 200) {
                  final data = jsonDecode(response.body);

                  if (data['success']) {

                    setState(() {
                      _messages.clear();
                      _currentConversationId = null;
                    });


                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('✅ Account reset successfully!'),
                        backgroundColor: Colors.green,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  } else {
                    throw Exception(data['error']);
                  }
                }
              } catch (e) {
                Navigator.pop(context);

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('❌ Error: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text(
              'Yes, Reset Everything',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }


  Future<void> _animateTyping(String fullText) async {
    setState(() {
      _isTyping = true;
      _typingText = "";
    });

    final words = fullText.split(' ');

    for (int i = 0; i < words.length; i++) {
      await Future.delayed(const Duration(milliseconds: 50)); // Speed of typing
      setState(() {
        _typingText += words[i] + ' ';
      });
    }

    setState(() => _isTyping = false);
  }

  Widget _buildCustomInput() {
    return Container(
      decoration: BoxDecoration(
        color: _backgroundColor,
        border: Border(
          top: BorderSide(
            color: _isDarkMode ? Colors.grey : Colors.black26,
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
                bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 8 : 4, // Shrink when keyboard appears
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // ATTACHMENT BUTTON
                  IconButton(
                    onPressed: _handleAttachmentPressed,
                    icon: Icon(Icons.attach_file, color: _iconColor),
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
                          hintText: "Type a message...",
                          hintStyle: TextStyle(
                            color: _isDarkMode ? Colors.white54 : Colors.black54,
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
                      ),
                    ),
                  ),


                  IconButton(
                    onPressed: _handleCustomSend,
                    icon: Icon(Icons.send, color: _iconColor),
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
  void _loadConversationMessages(Map conversationData) {
    setState(() {
      _messages.clear();
      _currentConversationId = conversationData['conversation_id']; // 👈 ADD
    });

    final messages = conversationData['messages'] as List;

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
        // Check if it starts with FILE: (our marker)
        if (content.startsWith('FILE:')) {
          final fileUrl = content.substring(5); // Remove "FILE:" prefix
          final fileName = fileUrl.split('/').last;

          final fileMessage = types.FileMessage(
            author: _bot,
            createdAt: DateTime.now().millisecondsSinceEpoch,
            id: const Uuid().v4(),
            name: fileName,
            uri: fileUrl,
            size: 1,
          );
          setState(() => _messages.insert(0, fileMessage));
        }
        // Check if it's an image message
        else if (content.startsWith('Generated image:') || content.startsWith('Edited image:')) {
          final filename = content.split(':').last.trim();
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
        // Regular text message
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

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Loaded: ${conversationData['title']}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildCustomTextMessage(types.TextMessage message, int messageWidth) {
    final codeRegex = RegExp(r'```[\s\S]*?```');
    final cleanText = message.text.replaceAll(codeRegex, "").trim();
    final hasCode = message.text.contains('```');
    final isBot = message.author.id == 'bot';

    // ✅ CHECK FOR WIKIPEDIA LINK
    final wikiLinkRegex = RegExp(r'🔗 Read more: (https://[^\s]+)');
    final wikiMatch = wikiLinkRegex.firstMatch(cleanText);

    // 🔥 WRAP THE ENTIRE CONTAINER WITH ALIGN
    return Align(
      alignment: isBot ? Alignment.centerLeft : Alignment.centerRight, // 👈 ADD THIS!
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: !isBot
              ? (_isDarkMode ? Colors.grey[900] : Colors.grey[300])
              : Colors.transparent,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isBot ? 4 : 18),
            bottomRight: Radius.circular(isBot ? 18 : 4),
          ),
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        child: Column(
          crossAxisAlignment: isBot ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            // ✅ TEXT BEFORE LINK (if Wikipedia message)
            if (wikiMatch != null && isBot)
              SelectableText(
                cleanText.substring(0, wikiMatch.start).trim(),
                style: TextStyle(
                  color: _textColor,
                  fontSize: 16,
                  height: 1.4,
                ),
              )
            else if (cleanText.isNotEmpty)
              SelectableText(
                cleanText,
                style: TextStyle(
                  color: _textColor,
                  fontSize: 16,
                  height: 1.4,
                ),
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
            ],

            // Code block handling
            if (hasCode)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ElevatedButton.icon(
                  onPressed: () => _showCodeDialog(message.text),
                  icon: const Icon(Icons.code, size: 16),
                  label: const Text('View Code'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),

            // Bot actions (TTS/Copy)
            if (isBot && cleanText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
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
        ),
      ),
    ); // 👈 CLOSE THE Align WIDGET
  }



  void _showCodeDialog(String fullText) {
    // Extract code from markdown
    final codeRegex = RegExp(r'```(\w+)?\n([\s\S]*?)```');
    final matches = codeRegex.allMatches(fullText);

    if (matches.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _backgroundColor,
        child: Container(
          padding: const EdgeInsets.all(16),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
            maxWidth: MediaQuery.of(context).size.width * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Code',
                    style: TextStyle(
                      color: _textColor,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: _textColor),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: matches.length,
                  itemBuilder: (context, index) {
                    final match = matches.elementAt(index);
                    final language = match.group(1) ?? 'text';
                    final code = match.group(2) ?? '';

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _isDarkMode ? Colors.grey[900] : Colors.grey[200],
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(8),
                              topRight: Radius.circular(8),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                language.toUpperCase(),
                                style: TextStyle(
                                  color: _textColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: code));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('✅ Code copied!'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.copy, size: 16),
                                label: const Text('Copy'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _isDarkMode ? Colors.black : Colors.white,
                            borderRadius: const BorderRadius.only(
                              bottomLeft: Radius.circular(8),
                              bottomRight: Radius.circular(8),
                            ),
                            border: Border.all(
                              color: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
                            ),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SelectableText(
                              code,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                color: _textColor,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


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

  void _handleCustomSend() async {
    final text = _textController.text.trim();
    _textController.clear();


    if (text.isNotEmpty && _pendingImages.isNotEmpty) {
      final imagesToSend = List<File>.from(_pendingImages);
      setState(() => _pendingImages.clear());


      final userTextMessage = types.TextMessage(
        author: _user,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: text,
      );

      setState(() {
        _messages.insert(0, userTextMessage);
      });


      for (final image in imagesToSend) {
        final bytes = await image.readAsBytes();
        final decoded = await decodeImageFromList(bytes);

        final imageMessage = types.ImageMessage(
          author: _user,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          id: const Uuid().v4(),
          uri: image.path,
          name: image.path.split('/').last,
          size: bytes.length,
          width: decoded.width.toDouble(),
          height: decoded.height.toDouble(),
        );

        setState(() {
          _messages.insert(0, imageMessage);
        });
      }


      await _sendTextAndImageToBackend(
        prompt: text,
        image: imagesToSend.first,
      );

      return;
    }


    if (text.isNotEmpty) {
      final userTextMessage = types.TextMessage(
        author: _user,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: text,
      );

      setState(() {
        _messages.insert(0, userTextMessage);
      });

      await _sendMessageToBackend(text);
      return;
    }


    if (_pendingImages.isNotEmpty) {
      final imagesToSend = List<File>.from(_pendingImages);
      setState(() => _pendingImages.clear());

      for (final image in imagesToSend) {
        final bytes = await image.readAsBytes();
        final decoded = await decodeImageFromList(bytes);

        final imageMessage = types.ImageMessage(
          author: _user,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          id: const Uuid().v4(),
          uri: image.path,
          name: image.path.split('/').last,
          size: bytes.length,
          width: decoded.width.toDouble(),
          height: decoded.height.toDouble(),
        );

        setState(() {
          _messages.insert(0, imageMessage);
        });
      }

      return;
    }
  }



  Future<void> _sendTextAndImageToBackend({
    required String prompt,
    required File image,
  }) async {
    setState(() => _isLoading = true);


    final promptLower = prompt.toLowerCase();


    final analyzeKeywords = ['error', 'wrong', 'fix', 'problem', 'issue', 'bug', 'what', 'help', 'debug', 'code'];


    final editKeywords = ['make', 'change', 'turn into', 'convert', 'edit', 'modify', 'anime', 'style', 'realistic'];

    bool shouldAnalyze = analyzeKeywords.any((k) => promptLower.contains(k));
    bool shouldEdit = editKeywords.any((k) => promptLower.contains(k));


    if (!shouldAnalyze && !shouldEdit) {

      shouldAnalyze = promptLower.contains('?') || promptLower.startsWith('what') || promptLower.startsWith('how');
    }


    if (shouldAnalyze) {
      try {
        await _sendImageForAnalysis(prompt: prompt, image: image);
      } finally {
        setState(() => _isLoading = false);
      }
    }
    else {
      try {


        final request = http.MultipartRequest(
          'POST',
          Uri.parse(AppConfig.editImageEndpoint),
        );

        request.fields['prompt'] = prompt;
        request.files.add(
          await http.MultipartFile.fromPath('image', image.path),
        );

        final response = await request.send();

        if (response.statusCode == 200) {
          final responseBody = await response.stream.bytesToString();
          final data = jsonDecode(responseBody);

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

        } else {
          debugPrint("Edit failed: ${response.statusCode}");
        }
      } catch (e) {
        debugPrint("Edit error: $e");
      } finally {
        setState(() => _isLoading = false);
      }
    }


  }
  Future<void> _sendImageForAnalysis({
    required String prompt,
    required File image,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(AppConfig.analyzeImageEndpoint),
      );


      request.fields['prompt'] = prompt;
      request.fields['user_id'] = _userId;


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
    } catch (e) {
      debugPrint("Analysis error: $e");
      setState(() => _isLoading = false);
    }
  }




  final _bot = const types.User(
    id: 'bot',
    imageUrl: 'asset:assets/images/img.png',
  );


  Future<void> _sendMessageToBackend(String userMessage) async {
    if (userMessage.trim().isEmpty) return;
    setState(() => _isLoading = true);

    try {
      final response = await http.post(
        Uri.parse(AppConfig.chatEndpoint),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'text': userMessage,
          'user_id': _userId,
          'conversation_id': _currentConversationId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final botReply = data['reply'] ?? "No reply from AI.";

        if (data.containsKey('conversation_id')) {
          _currentConversationId = data['conversation_id'];
        }

        final fileRegex = RegExp(r'(https?://\S+\.pdf|https?://\S+\.docx|https?://\S+\.pptx)');
        final fileMatch = fileRegex.firstMatch(botReply);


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
          // Clean the file URL
          String fileUrl = botReply.trim();


          if (fileUrl.startsWith('/')) {

            fileUrl = '${AppConfig.API_BASE_URL}$fileUrl';
          } else if (!fileUrl.startsWith('http')) {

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
        _showErrorInChat('Server Error: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorInChat('Connection failed. Is the server running?');
    }
  }


  void _showErrorInChat(String errorText) {
    setState(() {
      _messages.insert(0, types.TextMessage(
        author: _bot,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: errorText,
      ));
    });
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _textController.dispose();
    super.dispose();
  }





  void _addMessage(types.Message message) {
    setState(() {
      _messages.insert(0, message);
    });
  }

  void _handleAttachmentPressed() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.black,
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
                        builder: (context) => VoiceRecorderPage(isDarkMode: _isDarkMode),
                      ),
                    );

                    if (result != null && result.isNotEmpty) {
                      _sendMessageToBackend(result);
                    }
                  } else {

                    print("User denied the microphone!");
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
          Text(label, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }

  void _handleFileSelection() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
    );

    if (result != null && result.files.single.path != null) {
      setState(() {
        _pendingFile = File(result.files.single.path!);
        _pendingImages.clear(); // Clear all images if file is selected
      });
    }
  }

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


  void _handleCameraSelection() async {
    try {
      final cameras = await availableCameras();
      final firstCamera = cameras.first;

      final picture = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CameraPreviewScreen(camera: firstCamera),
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



  void _handleMessageTap(BuildContext _, types.Message message) async {
    if (message is types.ImageMessage && message.uri.startsWith('http')) {
      showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Center(
                child: Image.network(message.uri),
              ),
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

    if (message is types.FileMessage) {
      var localPath = message.uri;

      if (message.uri.startsWith('http')) {
        try {
          final index =
          _messages.indexWhere((element) => element.id == message.id);
          final updatedMessage =
          (_messages[index] as types.FileMessage).copyWith(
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
        } finally {
          final index =
          _messages.indexWhere((element) => element.id == message.id);
          final updatedMessage =
          (_messages[index] as types.FileMessage).copyWith(
            isLoading: null,
          );

          setState(() {
            _messages[index] = updatedMessage;
          });
        }
      }

      await OpenFilex.open(localPath);
    }
  }

  void _handlePreviewDataFetched(
      types.TextMessage message,
      types.PreviewData previewData,
      ) {
    final index = _messages.indexWhere((element) => element.id == message.id);
    final updatedMessage = (_messages[index] as types.TextMessage).copyWith(
      previewData: previewData,
    );

    setState(() {
      _messages[index] = updatedMessage;
    });
  }

  void _handleSendPressed(types.PartialText message) {

    final textMessage = types.TextMessage(
      author: _user,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      id: const Uuid().v4(),
      text: message.text,
    );

    _addMessage(textMessage);
  }

  void _loadMessages() async {
    try {
      final response = await rootBundle.loadString('assets/messages.json');
      final messages = (jsonDecode(response) as List)
          .map((e) => types.Message.fromJson(e as Map<String, dynamic>))
          .toList();

      setState(() {
        _messages = messages;
      });
    } catch (e) {

    }
  }
}

class CameraPreviewScreen extends StatefulWidget {
  final CameraDescription camera;
  const CameraPreviewScreen({super.key, required this.camera});

  @override
  State<CameraPreviewScreen> createState() => _CameraPreviewScreenState();
}

class _CameraPreviewScreenState extends State<CameraPreviewScreen> {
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
                              builder: (context) =>
                                  ConfirmPictureScreen(picturePath: picture.path),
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

class ConfirmPictureScreen extends StatelessWidget {
  final String picturePath;
  const ConfirmPictureScreen({super.key, required this.picturePath});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: Image.file(File(picturePath)),
          ),
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () {
                    Navigator.pop(context, false);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text("Retake"),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () {
                    Navigator.pop(context, true);
                  },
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

