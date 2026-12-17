;;; .emacs --- 入口 -*- lexical-binding: t -*-

(setq custom-file "~/.emacs.d/custom.el")

;; 后台把包编译成机器码时，包作者代码里的小毛病会弹警告窗口；不影响使用，不弹
(setq native-comp-async-report-warnings-errors 'silent)

(load "~/.emacs.rc/rc.el")
(load "~/.emacs.rc/misc-rc.el")

;;; Appearance
;; 打开时的窗口大小：宽 160 列，高 55 行
(add-to-list 'default-frame-alist '(width . 160))
(add-to-list 'default-frame-alist '(height . 55))

;; 没有图形支持的 Emacs（比如服务器上 --without-x 编译的）没有这两个函数
(when (fboundp 'tool-bar-mode) (tool-bar-mode 0))
(menu-bar-mode 0)
(when (fboundp 'scroll-bar-mode) (scroll-bar-mode 0))
(column-number-mode 1)
(show-paren-mode 1)
(blink-cursor-mode 0)

(set-face-attribute 'default nil :family "Source Code Pro" :height 120)

;; C-x C-+ / C-x C-- 改全局字体，换 buffer 后仍然有效
;; 内置 global-text-scale-adjust 连按不认 C-+，包一层把 Ctrl 连按补上
(defun rc/global-text-scale-adjust (increment)
  "全局放大/缩小字体。按一次后可继续按 + / - / 0，或按住 Ctrl 连按。"
  (interactive "p")
  (global-text-scale-adjust increment)
  (let ((map (make-sparse-keymap)))
    (dolist (mods '(() (control) (control meta)))
      (dolist (key '(?+ ?= ?- ?0))
        (define-key map (vector (append mods (list key)))
          #'rc/global-text-scale-adjust)))
    (set-transient-map map nil nil "Use %k for further adjustment")))
(global-set-key [remap text-scale-adjust] #'rc/global-text-scale-adjust)

;;用 y/n 回答，递归删除不再需要一个一个确认
(setq dired-deletion-confirmer #'y-or-n-p)
(setq dired-recursive-deletes 'always)

(setq display-line-numbers-type 'relative)
(global-display-line-numbers-mode 1)

(rc/require-theme 'gruber-darker)

;; 覆盖主题默认的黄色光标为淡紫色（同时对新建 frame 生效）
(set-face-attribute 'cursor nil :background "#857BC1")
(add-to-list 'default-frame-alist '(cursor-color . "#857BC1"))

(rc/require 'smart-mode-line)
(setq sml/no-confirm-load-theme t
      sml/theme 'respectful)
(sml/setup)

(load "~/.emacs.rc/dashboard-rc.el")

;;; Indentation
;; 缩进用 4 个空格（参考 rexim/dotfiles；Makefile 等模式会自动覆盖为 Tab）
(setq-default indent-tabs-mode nil
              tab-width 4)
(setq-default c-basic-offset 4
              c-default-style '((java-mode . "java")
                                (awk-mode . "awk")
                                (other . "bsd")))
(setq c-ts-mode-indent-offset 4)
;; C 的大括号风格：默认 gnu 会把单独一行的 { 再缩进一级，换成 bsd
(setq c-ts-mode-indent-style 'bsd)

;;; tree-sitter：语法高亮改用 *-ts-mode（Emacs 支持 tree-sitter）

;; 语法高亮调用在第 4 级

(setq treesit-font-lock-level 4)

(dolist (remap '((c . ((c-mode . c-ts-mode)
                       (c-or-c++-mode . c-or-c++-ts-mode)))
                 (cpp . ((c++-mode . c++-ts-mode)))
                 (python . ((python-mode . python-ts-mode)))
                 (rust . ((rust-mode . rust-ts-mode)))))
  (when (and (fboundp 'treesit-language-available-p)
             (treesit-language-available-p (car remap)))
    (dolist (pair (cdr remap))
      (add-to-list 'major-mode-remap-alist pair))))

;; tree-sitter-c 把 #define 这一行剩余的文字收成 preproc_arg，
;; 行尾的 // 注释不会变成 comment 节点，所以和宏正文一个颜色。
;; /* */ 仍然是 comment，不受影响。字符串里的 // 节点不是 preproc_arg，也不会被标成注释。
(defun rc/c-ts-fontify-preproc-line-comment (limit)
  "给 #define 行里被吃进宏正文的 // 注释上色。"
  (let (found)
    (while (and (not found) (re-search-forward "//" limit t))
      (let ((start (match-beginning 0))
            (node (treesit-node-at (match-beginning 0))))
        (when (and node (equal (treesit-node-type node) "preproc_arg"))
          (goto-char start)
          (when (looking-at "//.*")
            (goto-char (match-end 0))
            (setq found t)))))
    found))

(defun rc/c-ts-setup-preproc-comments ()
  (font-lock-add-keywords
   nil
   '((rc/c-ts-fontify-preproc-line-comment (0 font-lock-comment-face t)))))

(add-hook 'c-ts-mode-hook #'rc/c-ts-setup-preproc-comments)
(add-hook 'c++-ts-mode-hook #'rc/c-ts-setup-preproc-comments)

;;; Editing
(rc/require 'drag-stuff)
(global-set-key (kbd "<M-up>")   'drag-stuff-up)
(global-set-key (kbd "<M-down>") 'drag-stuff-down)

;;; Whitespace
;; 空格显示为 ·、硬 Tab 显示为 »，行尾空白与文末多余空行标色，保存时自动删掉
;; 参考 rexim/dotfiles；只保留常用标记，避免满屏干扰色块和行尾 $
(require 'whitespace)
(setq whitespace-style '(face spaces tabs trailing empty space-mark tab-mark))

(defun rc/set-up-whitespace-handling ()
  (interactive)
  (whitespace-mode 1)
  (add-hook 'before-save-hook #'delete-trailing-whitespace nil t))

(dolist (hook '(prog-mode-hook
                markdown-mode-hook
                yaml-mode-hook
                conf-mode-hook))
  (add-hook hook #'rc/set-up-whitespace-handling))

;;; Compilation
;; M-x compile 的输出按 ANSI 颜色渲染，错误、警告更好认
(require 'ansi-color)

(defun rc/colorize-compilation-buffer ()
  (read-only-mode 'toggle)
  (ansi-color-apply-on-region compilation-filter-start (point))
  (read-only-mode 'toggle))

(add-hook 'compilation-filter-hook #'rc/colorize-compilation-buffer)

;;; multiple cursors
(rc/require 'multiple-cursors)

(global-set-key (kbd "C-S-c C-S-c") 'mc/edit-lines)
(global-set-key (kbd "C->")         'mc/mark-next-like-this)
(global-set-key (kbd "C-<")         'mc/mark-previous-like-this)
(global-set-key (kbd "C-c C-<")     'mc/mark-all-like-this)
(global-set-key (kbd "C-\"")        'mc/skip-to-next-like-this)
(global-set-key (kbd "C-:")         'mc/skip-to-previous-like-this)

;;; windmove：Shift+方向键切换窗口
(windmove-default-keybindings)

;;; dired
;; 开两个 dired 窗口时，复制/移动的目标默认填另一个窗口的目录
(setq-default dired-dwim-target t)
;; 显示隐藏文件，大小用 K/M/G
(setq dired-listing-switches "-alh")

;;; savehist：记住 minibuffer 历史（compile 命令、搜索记录等）
(savehist-mode 1)

;;; ido：M-x、C-x C-f、C-x b 等补全，候选横排显示，C-s / C-r 切换
(rc/require 'ido-completing-read+)
(require 'ido-completing-read+)

;; 模糊匹配：输入 gtr 就能匹配 gt-translate
(setq ido-enable-flex-matching t)

(ido-mode 1)
(ido-everywhere 1)
(ido-ubiquitous-mode 1)   ; 让其它用 completing-read 的地方也走 ido

;;; amx：增强 M-x（smex 的维护分支，参考 rexim/dotfiles）
;; 优先展示最近使用和使用次数最多的命令，历史持久化到 ~/.emacs.d/amx-items
(rc/require 'amx)
(require 'amx)
(setq amx-backend 'ido)
(amx-mode 1)

;;; Company
(rc/require 'company)
(require 'company)

(setq company-minimum-prefix-length 2
      company-idle-delay 0.2
      company-tooltip-align-annotations t
      company-selection-wrap-around t
      company-show-quick-access t)
(global-company-mode 1)

(define-key company-active-map (kbd "C-n")   'company-select-next)
(define-key company-active-map (kbd "C-p")   'company-select-previous)
(define-key company-active-map (kbd "<tab>") 'company-complete-selection)
(define-key company-active-map (kbd "TAB")   'company-complete-selection)

;;; Flycheck：诊断（错误/警告），lsp-mode 会自动对接
(rc/require 'flycheck)
(require 'flycheck)

;; C / C++ 不用 LSP，直接让 flycheck 调 gcc 检查（少括号、分号、类型错误等），边写边标红
(dolist (hook '(c-mode-hook c++-mode-hook c-ts-mode-hook c++-ts-mode-hook))
  (add-hook hook #'flycheck-mode))

;;; Rust 主模式（C / Python 用 Emacs 内置的）
(rc/require 'rust-mode)

;;; LSP：打开 Rust / Python 文件后自动启动对应语言服务器
;; C / C++ 不用：clangd 会在输入时改格式，写 C 不习惯
(rc/require 'lsp-mode 'lsp-ui 'yasnippet)

;; 前缀必须在加载 lsp-mode 之前设置
(setq lsp-keymap-prefix "C-c l")
(require 'lsp-mode)
(require 'yasnippet)

(setq lsp-idle-delay 0.1
      lsp-auto-guess-root t
      lsp-keep-workspace-alive nil
      lsp-inlay-hint-enable t
      ;; 关掉已过时的 Python 服务器，优先用 pylsp
      lsp-disabled-clients '(pyls mspyls)
      ;; Rust：rust-analyzer
      lsp-rust-analyzer-cargo-watch-command "clippy"
      lsp-rust-analyzer-display-chaining-hints t
      lsp-rust-analyzer-display-closure-return-type-hints t)

(dolist (hook '(rust-mode-hook rust-ts-mode-hook
                python-mode-hook python-ts-mode-hook))
  (add-hook hook #'lsp-deferred))

(add-hook 'lsp-mode-hook #'lsp-enable-which-key-integration)
;; 代码片段：rust-analyzer 的重构/补全需要 yasnippet
(add-hook 'lsp-mode-hook #'yas-minor-mode)

;; 格式只交给一方管：打字时用编辑模式自己的缩进，LSP 不插手
(setq lsp-enable-on-type-formatting nil   ; 输入 ; } 回车后不自动改格式
      lsp-enable-indentation nil)         ; 缩进选区时不交给 LSP

;;; apheleia：保存时用格式化工具整理整个文件，光标不乱跳
;; Rust 用 rustfmt；Python 装了 ruff 才开；C 先不开（需要项目里有 .clang-format）
(rc/require 'apheleia)
(require 'apheleia)

(setf (alist-get 'python-mode apheleia-mode-alist) 'ruff
      (alist-get 'python-ts-mode apheleia-mode-alist) 'ruff)

(add-hook 'rust-mode-hook #'apheleia-mode)
(add-hook 'rust-ts-mode-hook #'apheleia-mode)
(when (executable-find "ruff")
  (add-hook 'python-mode-hook #'apheleia-mode)
  (add-hook 'python-ts-mode-hook #'apheleia-mode))

;;; magit：C-x g 打开状态窗口
(rc/require 'magit)
(global-set-key (kbd "C-x g") 'magit-status)

;;; 翻译：选中英文后按 C-c t，译文在侧边窗口显示（没有选中时翻译光标处的单词）
(rc/require 'gt)
(require 'gt)

(setq gt-langs '(en zh)
      gt-default-translator
      (gt-translator :engines (gt-bing-engine)
                     :render (gt-buffer-render)))
(global-set-key (kbd "C-c t") 'gt-translate)

;;; nov：用 C-x C-f 打开 .epub 就进入阅读模式
(rc/require 'nov)
(add-to-list 'auto-mode-alist '("\\.epub\\'" . nov-mode))

;; 每行最多 80 个字符，太宽了读着累
(setq nov-text-width 80)
;; 阅读时不要行号
(add-hook 'nov-mode-hook (lambda () (display-line-numbers-mode -1)))

;;; Markdown：打开就是原始文本，代码块按对应语言高亮
(rc/require 'markdown-mode)
(setq markdown-fontify-code-blocks-natively t)

;;; etaf-md：在 Emacs 缓冲区里渲染 Markdown，不开浏览器
;; C-c m：源文件留在左边，右边实时预览；再按一次关闭预览
;; 预览里按 q 关闭，t 换主题，e 跳回源文件对应行
(rc/require 'etaf-md)
(with-eval-after-load 'markdown-mode
  (define-key markdown-mode-map (kbd "C-c m") 'etaf-md-preview))

;;; vterm：Windows 上用不了
(unless (eq system-type 'windows-nt)
  (load "~/.emacs.rc/vterm-rc.el"))

(when (file-exists-p custom-file)
  (load custom-file nil t))

;; 优化段：
;;1. 括号匹配改为 0 延迟，消除视觉上的慢半拍
(setq show-paren-delay 0)

;; 2. 纯代码/中英文环境关闭双向文本（BiDi）重排计算，显著降低每次击键的重绘开销
(setq-default bidi-display-reordering 'left-to-right
              bidi-paragraph-direction 'left-to-right)
(setq bidi-inhibit-bpa t)

;; 3. 减少滚动和光标移动时的重绘卡顿
(setq fast-but-imprecise-scrolling t
      auto-window-vscroll nil
      redisplay-skip-fontification-on-input t)

;; 4. 用 ultra-scroll 替代原生平滑滚动（会自动启用并接管 pixel-scroll-precision-mode）
(rc/require 'ultra-scroll)
(setq scroll-conservatively 3)
(ultra-scroll-mode 1)
