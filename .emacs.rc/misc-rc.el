;;; misc-rc.el --- 编码、PATH、剪贴板 -*- lexical-binding: t -*-

(prefer-coding-system 'utf-8)
(set-default-coding-systems 'utf-8)
(set-terminal-coding-system 'utf-8)
(set-keyboard-coding-system 'utf-8)
(setq default-buffer-file-coding-system 'utf-8)

;; 图形界面启动的 Emacs 经常没有这些目录（后两个是 macOS 上 Homebrew 的位置）
(dolist (dir '("~/.local/bin" "~/.cargo/bin" "/opt/homebrew/bin" "/usr/local/bin"))
  (let ((path (expand-file-name dir)))
    (when (file-directory-p path)
      (add-to-list 'exec-path path)
      (unless (string-match-p (regexp-quote path) (or (getenv "PATH") ""))
        (setenv "PATH" (concat path path-separator (getenv "PATH")))))))

;; 剪贴板：Linux 上通过 wl-copy / xclip 与系统剪贴板同步（文本经 stdin 传入）
;; Windows 用 Emacs 自带的剪贴板支持，不需要这段
(defun rc/clipboard-copy-command ()
  (cond ((executable-find "wl-copy") '("wl-copy"))
        ((executable-find "xclip") '("xclip" "-selection" "clipboard"))))

(defun rc/clipboard-copy (text)
  "用 wl-copy 或 xclip 把 TEXT 复制到系统剪贴板。"
  (let ((proc (make-process :name "clipboard-copy"
                            :command (rc/clipboard-copy-command)
                            :buffer nil
                            :connection-type 'pipe
                            :noquery t)))
    (process-send-string proc text)
    (process-send-eof proc)))

(when (and (eq system-type 'gnu/linux) (rc/clipboard-copy-command))
  (setq interprogram-cut-function #'rc/clipboard-copy))

;;; macOS
(when (eq system-type 'darwin)
  ;; Command 当 Meta（位置和 Linux 的 Alt 一样），Option 当 Super
  (setq mac-command-modifier 'meta
        mac-option-modifier 'super)
  ;; 深色标题栏（Linux 上是 early-init.el 里的 GTK_THEME）
  (add-to-list 'default-frame-alist '(ns-transparent-titlebar . t))
  (add-to-list 'default-frame-alist '(ns-appearance . dark))
  ;; macOS 自带的 ls 不支持 --dired
  (setq dired-use-ls-dired nil))

;;; 编辑时的小工具

;; 不留 foo~ 备份文件
(setq make-backup-files nil)
;; 退出 Emacs 时用 y/n 确认
(setq confirm-kill-emacs 'y-or-n-p)

(defun rc/duplicate-line ()
  "复制当前行，光标留在新行同一列。"
  (interactive)
  (let ((column (- (point) (line-beginning-position)))
        (line (let ((s (thing-at-point 'line t)))
                ;; thing-at-point 会带上行尾换行，插回去前去掉，否则多出空行
                (if (and s (string-suffix-p "\n" s)) (substring s 0 -1) (or s "")))))
    (move-end-of-line 1)
    (newline)
    (insert line)
    (move-beginning-of-line 1)
    (forward-char column)))

(global-set-key (kbd "C-,") #'rc/duplicate-line)

(defun rc/unfill-paragraph ()
  "把当前段落的多行合并成一行（fill-paragraph 的逆操作）。"
  (interactive)
  ;; c-ts-mode 把 fill-paragraph-function 设成只填充注释，

  (let ((fill-column 90002000)
        (fill-paragraph-function nil)
        (adaptive-fill-mode nil))
    (fill-paragraph nil)))

(global-set-key (kbd "C-c M-q") #'rc/unfill-paragraph)

(defun rc/put-file-name-on-clipboard ()
  "把当前 buffer 的文件路径放进剪贴板。"
  (interactive)
  (let ((filename (buffer-file-name)))
    (if filename
        (progn
          (kill-new filename)
          (message filename))
      (message "当前 buffer 没有对应文件"))))

(global-set-key (kbd "C-c p") #'rc/put-file-name-on-clipboard)
