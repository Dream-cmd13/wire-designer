import { useEffect, type ReactNode } from 'react';
import { ActionToast } from './ActionToast';

interface ConfirmToastProps {
  title?: string;
  message: string;
  confirmLabel?: string;
  cancelLabel?: string;
  tone?: 'default' | 'success' | 'danger';
  destructive?: boolean;
  confirmIcon?: ReactNode;
  onConfirm: () => void;
  onCancel: () => void;
  position?: 'top' | 'center';
}

export function ConfirmToast({
  title = '确认操作',
  message,
  confirmLabel = '确认',
  cancelLabel = '取消',
  tone = 'danger',
  destructive = true,
  confirmIcon,
  onConfirm,
  onCancel,
  position = 'center',
}: ConfirmToastProps) {
  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onCancel();
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [onCancel]);

  return (
    <ActionToast
      role="alertdialog"
      tone={tone}
      position={position}
      title={title}
      message={message}
      primaryAction={{
        label: confirmLabel,
        onClick: onConfirm,
        destructive,
        icon: confirmIcon,
      }}
      secondaryAction={{ label: cancelLabel, onClick: onCancel }}
      onClose={onCancel}
    />
  );
}
