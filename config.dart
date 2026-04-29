class AppConfig {

  static const String API_BASE_URL = 'http://10.0.2.2:8000';


  static String get chatEndpoint => '$API_BASE_URL/chat';
  static String get translateEndpoint => '$API_BASE_URL/translate';
  static String get analyzeImageEndpoint => '$API_BASE_URL/analyze-image';
  static String get editImageEndpoint => '$API_BASE_URL/image-edit';
  static String get feedbackEndpoint => '$API_BASE_URL/feedback';


  static String resetAccountEndpoint(String userId) =>
      '$API_BASE_URL/reset-account/$userId';

  static String conversationsEndpoint(String userId) =>
      '$API_BASE_URL/conversations/$userId';

  static String conversationMessagesEndpoint(int conversationId) =>
      '$API_BASE_URL/conversation/$conversationId';

  static String imagesEndpoint(String userId) =>
      '$API_BASE_URL/images/$userId';

  static String filesEndpoint(String userId) =>
      '$API_BASE_URL/files/$userId';

  static String deleteConversationEndpoint(int conversationId) =>
      '$API_BASE_URL/conversation/$conversationId';

  static String renameConversationEndpoint(int conversationId, String newTitle) =>
      '$API_BASE_URL/conversation/$conversationId/rename?new_title=$newTitle';




  static String privacyCheckEndpoint(String userId) =>
      '$API_BASE_URL/privacy/check/$userId';


  static String get privacySetupEndpoint => '$API_BASE_URL/privacy/setup';


  static String get privacyVerifyEndpoint => '$API_BASE_URL/privacy/verify';


  static String get privacyChatEndpoint => '$API_BASE_URL/privacy/chat';


  static String privacyConversationsEndpoint(String userId) =>
      '$API_BASE_URL/privacy/conversations/$userId';


  static String privacyConversationMessagesEndpoint(int conversationId) =>
      '$API_BASE_URL/privacy/conversation/$conversationId';


  static String deletePrivacyConversationEndpoint(int conversationId) =>
      '$API_BASE_URL/privacy/conversation/$conversationId';


  static String renamePrivacyConversationEndpoint(int conversationId, String newTitle) =>
      '$API_BASE_URL/privacy/conversation/$conversationId/rename?new_title=$newTitle';


  static String privacyImagesEndpoint(String userId) =>
      '$API_BASE_URL/privacy/images/$userId';


  static String privacyFilesEndpoint(String userId) =>
      '$API_BASE_URL/privacy/files/$userId';


  static String deletePrivacyFileEndpoint(int fileId) =>
      '$API_BASE_URL/privacy/file/$fileId';


  static String renamePrivacyFileEndpoint(int fileId, String newName) =>
      '$API_BASE_URL/privacy/file/$fileId/rename?new_name=$newName';


  static String resetPrivacyEndpoint(String userId) =>
      '$API_BASE_URL/privacy/reset/$userId';

  static String get privacyAnalyzeImageEndpoint => '$API_BASE_URL/privacy/analyze-image';
}
