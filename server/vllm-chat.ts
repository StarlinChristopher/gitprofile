type ChatRole = 'system' | 'user' | 'assistant';
type ChatMessage = { role: ChatRole; content: string };
type VllmChatOptions = {
  apiUrl?: string;
  apiKey?: string;
  model?: string;
  fetcher?: typeof fetch;
};

const MAX_MESSAGES = 20;
const MAX_MESSAGE_CHARS = 6000;
const MAX_TOTAL_CHARS = 16000;

export const postVllmChat = async (
  body: unknown,
  options: VllmChatOptions = {},
): Promise<Response> => {
  if (!body || typeof body !== 'object' || !('messages' in body)) {
    return Response.json(
      { message: 'A messages array is required.' },
      { status: 400 },
    );
  }

  const messages = (body as { messages?: unknown }).messages;
  if (
    !Array.isArray(messages) ||
    messages.length === 0 ||
    messages.length > MAX_MESSAGES
  ) {
    return Response.json(
      { message: 'Send between 1 and 20 messages.' },
      { status: 400 },
    );
  }

  let totalChars = 0;
  const safeMessages: ChatMessage[] = [];
  for (const message of messages) {
    if (
      !message ||
      typeof message !== 'object' ||
      !('role' in message) ||
      !('content' in message)
    ) {
      return Response.json(
        { message: 'Invalid chat message.' },
        { status: 400 },
      );
    }

    const candidate = message as { role: unknown; content: unknown };
    if (
      !['system', 'user', 'assistant'].includes(String(candidate.role)) ||
      typeof candidate.content !== 'string' ||
      candidate.content.trim().length === 0 ||
      candidate.content.length > MAX_MESSAGE_CHARS
    ) {
      return Response.json(
        { message: 'Invalid chat message.' },
        { status: 400 },
      );
    }
    totalChars += candidate.content.length;
    if (totalChars > MAX_TOTAL_CHARS) {
      return Response.json(
        { message: 'Chat history is too large.' },
        { status: 413 },
      );
    }
    safeMessages.push({
      role: candidate.role as ChatRole,
      content: candidate.content,
    });
  }

  const apiUrl =
    options.apiUrl ??
    process.env.VLLM_API_URL ??
    'http://vllm:8000/v1/chat/completions';
  const model =
    options.model ?? process.env.VLLM_MODEL ?? 'Qwen/Qwen2.5-1.5B-Instruct';
  const apiKey = options.apiKey ?? process.env.VLLM_API_KEY;

  try {
    const upstream = await (options.fetcher ?? fetch)(apiUrl, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(apiKey ? { Authorization: `Bearer ${apiKey}` } : {}),
      },
      body: JSON.stringify({ model, messages: safeMessages, stream: false }),
      signal: AbortSignal.timeout(120_000),
    });

    if (!upstream.ok) {
      return Response.json(
        { message: `The model server returned HTTP ${upstream.status}.` },
        { status: 502 },
      );
    }
    const result: unknown = await upstream.json();
    return Response.json(result);
  } catch {
    return Response.json(
      { message: 'The model server is unavailable.' },
      { status: 502 },
    );
  }
};
