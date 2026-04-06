public with sharing class GeminiController {

    private static final String GEMINI_MODEL = 'gemini-2.5-flash';
    private static final String API_KEY = 'AIzaSyDbvqdzOuq630TLy2DrHvMR8b3nPWkW9Ls';

    @InvocableMethod(label='Get Gemini Response' description='Get Gemini Response' category='Gemini AI Studio')
    public static List<Response> getGeminiResponse(List<String> userInput) {
        List<Response> responses = new List<Response>();
        for (String input : userInput) {
            String answer = getGeminiResponse(input, null);
            responses.add(new Response(answer));
        }
        return responses;
    }

    @AuraEnabled(cacheable=false)
    public static String getGeminiResponse(String query, String history) {
        if (String.isBlank(query)) {
            return 'Please enter a question';
        }
        Http http = new Http();
        HttpRequest req = new HttpRequest();

        req.setEndpoint('https://generativelanguage.googleapis.com/v1/models/' + GEMINI_MODEL + ':generateContent?key='+ API_KEY);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(120000);

        List<Object> contents = new List<Object>();

        // Previous conversation
        if (!String.isBlank(history)) {
            List<Object> chats =
                (List<Object>) JSON.deserializeUntyped(history);

            for (Object obj : chats) {
                Map<String, Object> chat = (Map<String, Object>) obj;

                contents.add(new Map<String, Object>{
                    'role' => 'user',
                    'parts' => new List<Object>{
                        new Map<String, Object>{ 'text' => chat.get('question') }
                    }
                });

                // ⚠️ Send RAW text to Gemini (not HTML)
                contents.add(new Map<String, Object>{
                    'role' => 'model',
                    'parts' => new List<Object>{
                        new Map<String, Object>{ 'text' => stripHtml(chat.get('answer')) }
                    }
                });
            }
        }

        // New question
        contents.add(new Map<String, Object>{
            'role' => 'user',
            'parts' => new List<Object>{
                new Map<String, Object>{ 'text' => query }
            }
        });

        req.setBody(JSON.serialize(new Map<String, Object>{
            'contents' => contents
        }));

        HttpResponse res = http.send(req);

        if (res.getStatusCode() == 200) {
            Map<String, Object> result =
                (Map<String, Object>) JSON.deserializeUntyped(res.getBody());

            List<Object> candidates = (List<Object>) result.get('candidates');

            if (!candidates.isEmpty()) {
                Map<String, Object> content =
                    (Map<String, Object>) ((Map<String, Object>) candidates[0]).get('content');

                List<Object> parts = (List<Object>) content.get('parts');

                String rawText = (String) ((Map<String, Object>) parts[0]).get('text');
                String textData = rawText.replaceAll('\\n', '').replaceAll('(?m)^- (.*)$', '').replaceAll('(?s)(<li>.*?</li>)', '').replace('*', '');
                // ✅ Convert Markdown → HTML
                return textData;
            }
        }
        return 'No response from Gemini';
    }

    // -----------------------------
    // Markdown → HTML Converter
    // -----------------------------
    private static String markdownToHtml(String text) {

        if (String.isBlank(text)) return '';

        text = text.replaceAll('(?m)^### (.*)$', '<h3>$1</h3>');
        text = text.replaceAll('(?m)^## (.*)$', '<h2>$1</h2>');
        text = text.replaceAll('(?m)^# (.*)$', '<h1>$1</h1>');

        text = text.replaceAll('\\*\\*(.*?)\\*\\*', '<b>$1</b>');
        text = text.replaceAll('`([^`]*)`', '<code>$1</code>');
        text = text.replaceAll('(?s)```(.*?)```', '<pre><code>$1</code></pre>');

        text = text.replaceAll('(?m)^- (.*)$', '<li>$1</li>');
        text = text.replaceAll('(?s)(<li>.*?</li>)', '<ul>$1</ul>');

        text = text.replaceAll('\\n', '<br/>');

        return text;
    }

    // Remove HTML before sending back to Gemini
    private static String stripHtml(Object htmlText) {
        if (htmlText == null) return '';
        return String.valueOf(htmlText).replaceAll('<[^>]*>', '');
    }

    public class Response {
        @InvocableVariable
        public String answer;

        public Response(String answer) {
            this.answer = answer;
        }
    }
}
