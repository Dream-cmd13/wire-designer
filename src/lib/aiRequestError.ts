function validRequestId(id: unknown): id is string {
  return typeof id === 'string' && id.length === 16 && /^[0-9a-f]{16}$/.test(id);
}

export function withRequestId(message: string, id: unknown): string {
  if (!validRequestId(id)) return message;
  const suffix = `（追踪码 ${id}）`;
  return message.includes(suffix) ? message : message + suffix;
}

export function aiRequestError(response: Response, message: string) {
  const { status } = response;
  const requestId = response.headers.get('X-Request-Id');
  const show = status === 409 || status === 429 || (status >= 500 && status <= 599);
  return Object.assign(new Error(show ? withRequestId(String(message), requestId) : message), {
    status,
    ...(validRequestId(requestId) ? { requestId } : {}),
  });
}
