import { Trash2 } from 'lucide-react';
import { ConfirmToast } from './ConfirmToast';

interface DeleteConfirmToastProps {
  title?: string;
  message: string;
  confirmLabel?: string;
  onConfirm: () => void;
  onCancel: () => void;
  position?: 'top' | 'center';
}

export function DeleteConfirmToast({
  title = '确认删除',
  message,
  confirmLabel = '删除',
  onConfirm,
  onCancel,
  position = 'center',
}: DeleteConfirmToastProps) {
  return (
    <ConfirmToast
      title={title}
      message={message}
      confirmLabel={confirmLabel}
      cancelLabel="取消"
      tone="danger"
      destructive
      confirmIcon={<Trash2 className="h-3.5 w-3.5" />}
      position={position}
      onConfirm={onConfirm}
      onCancel={onCancel}
    />
  );
}

