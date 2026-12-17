;;; early-init.el --- 第一帧创建前的设置 -*- lexical-binding: t -*-

(setenv "GTK_THEME" "Adwaita:dark")

;; Emacs 31 起，加载没写 lexical-binding 声明的 .el 会弹警告
(setq warning-suppress-log-types '((files missing-lexbind-cookie)))

;; 消除 emacs-pgtk 在 Wayland 下的输入事件循环延迟
(when (boundp 'pgtk-wait-for-event-timeout)
  (setq pgtk-wait-for-event-timeout 0))
