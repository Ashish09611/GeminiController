import { LightningElement, track } from 'lwc';
import getGeminiResponse from '@salesforce/apex/GeminiController.getGeminiResponse';

export default class GeminiComponent extends LightningElement {

    @track userInput = '';
    @track chatHistory = [];
    isLoading = false;

    handleInput(event) {
        this.userInput = event.target.value;
    }

    handleSubmit() {
        if (!this.userInput.trim()) return;

        const question = this.userInput;

        // User message
        this.chatHistory = [
            ...this.chatHistory,
            {
                id: Date.now(),
                message: question,
                isUser: true,
                isBot: false
            }
        ];

        this.userInput = '';

        // Thinking message
        const thinkingId = Date.now() + 1;
        this.chatHistory = [
            ...this.chatHistory,
            {
                id: thinkingId,
                message: '<i>Gemini is thinking...</i>',
                isUser: false,
                isBot: true
            }
        ];

        this.isLoading = true;

        getGeminiResponse({ query: question })
            .then(result => {
                this.updateBotMessage(thinkingId, result);
                // 🔊 Speak Gemini response automatically
                this.speak(result);
            })
            .catch(() => {
                this.updateBotMessage(
                    thinkingId,
                    '<span class="slds-text-color_error">Error generating response</span>'
                );
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    updateBotMessage(id, message) {
        this.chatHistory = this.chatHistory.map(chat =>
            chat.id === id ? { ...chat, message } : chat
        );

    }

    // handleClear resets the chat history and user input, allowing users to start a new conversation with Gemini without refreshing the page. This method is typically called when a "Clear Chat" button is clicked.
    handleClear() {
        this.chatHistory = [];
        this.userInput = '';
    }

    SpeakLastResponse() {
        // Find the last bot message
        const lastBotMessage = [...this.chatHistory]
            .reverse()
            .find(chat => chat.isBot);

        if (lastBotMessage) {
            this.speak(lastBotMessage.message);
        }
    }

    // =========================
    // 🔊 Text To Speech
    // =========================
    speak(text) {
        if (!window.speechSynthesis || !text) return;

        // Stop any previous speech
        window.speechSynthesis.cancel();

        const utterance = new SpeechSynthesisUtterance(
            this.stripHtml(text)
        );

        utterance.lang = 'en-IN'; // or en-US
        utterance.rate = 1;
        utterance.pitch = 1;
        utterance.volume = 1;

        window.speechSynthesis.speak(utterance);
    }

    stopSpeaking() {
        if (window.speechSynthesis) {
            window.speechSynthesis.cancel();
        }
    }

    // Remove HTML before speaking
    stripHtml(html) {
        return html.replace(/<[^>]*>/g, '');
    }

}
