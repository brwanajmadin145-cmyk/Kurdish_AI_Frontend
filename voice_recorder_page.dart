import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
// We only use the main package to avoid the "black text" error for your demo
import 'package:webview_flutter_android/webview_flutter_android.dart';

class VoiceRecorderPage extends StatefulWidget {
  final bool isDarkMode;
  const VoiceRecorderPage({Key? key, required this.isDarkMode}) : super(key: key);

  @override
  State<VoiceRecorderPage> createState() => _VoiceRecorderPageState();
}

class _VoiceRecorderPageState extends State<VoiceRecorderPage> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(widget.isDarkMode ? Colors.black : Colors.white)
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (JavaScriptMessage message) {
          // This closes the page and sends the text back to ChatPage
          Navigator.pop(context, message.message);
        },
      );

    // Permission fix for Android
    if (controller.platform is AndroidWebViewController) {
      (controller.platform as AndroidWebViewController).setOnPlatformPermissionRequest(
            (request) => request.grant(),
      );
    }

    controller.loadHtmlString(_getHtmlContent());
  }

  String _getHtmlContent() {
    return '''
    <!DOCTYPE html>
    <html>
    <head>
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <style>
        body { 
          background: ${widget.isDarkMode ? '#000' : '#fff'}; 
          color: ${widget.isDarkMode ? '#fff' : '#000'}; 
          text-align: center; font-family: sans-serif; 
          display: flex; flex-direction: column; align-items: center; justify-content: center; height: 100vh; margin: 0;
        }
        #micBtn { 
          width: 90px; height: 90px; border-radius: 50%; border: none; 
          background: #007AFF; color: white; font-size: 35px; cursor: pointer;
        }
        .listening { background: #ff3b30 !important; animation: pulse 1s infinite; }
        
        #sendBtn {
          margin-top: 30px; padding: 15px 50px; border-radius: 30px; border: none;
          background: #34c759; color: white; font-size: 18px; font-weight: bold;
          cursor: pointer; transition: 0.3s;
          opacity: 0.3; /* Hidden/Disabled look at start */
        }

        @keyframes pulse { 0% { transform: scale(1); } 50% { transform: scale(1.1); } 100% { transform: scale(1); } }
        
        #text { margin: 20px; font-size: 18px; padding: 20px; min-height: 60px; width: 80%; 
                background: ${widget.isDarkMode ? '#222' : '#eee'}; border-radius: 15px; }
      </style>
    </head>
    <body>
      <div id="text">Tap the mic and start talking...</div>
      
      <button id="micBtn" onclick="toggle()">🎤</button>
      
      <button id="sendBtn" onclick="sendToFlutter()">SEND TO AI 🚀</button>

      <script>
        let rec;
        let active = false;
        let transcript = "";

        function toggle() {
          const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
          if (!SR) return alert("Mic not supported");

          if (!rec) {
            rec = new SR();
            rec.continuous = true;
            rec.interimResults = true;

            rec.onstart = () => {
              active = true;
              document.getElementById('micBtn').classList.add('listening');
              document.getElementById('text').innerText = "Listening...";
            };

            rec.onresult = (e) => {
              let t = "";
              for (let i = 0; i < e.results.length; i++) t += e.results[i][0].transcript;
              transcript = t;
              document.getElementById('text').innerText = t;
              // Make send button bright when we have text
              document.getElementById('sendBtn').style.opacity = "1";
            };

            rec.onend = () => {
              active = false;
              document.getElementById('micBtn').classList.remove('listening');
            };
          }

          if (active) { rec.stop(); } else { rec.start(); }
        }

        function sendToFlutter() {
          if(transcript.length > 0) {
             Flutter.postMessage(transcript);
          } else {
             alert("Please speak something first!");
          }
        }
      </script>
    </body>
    </html>
    ''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.isDarkMode ? Colors.black : Colors.white,
      appBar: AppBar(title: const Text('Voice Recorder')),
      body: WebViewWidget(controller: controller),
    );
  }
}