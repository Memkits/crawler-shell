
{}
  :about "|Machine-generated snapshot. Do not edit directly — changes will be overwritten. Use `calcit query` to inspect and `calcit edit`/`calcit tree` to modify. Run `calcit docs agents --contract` before mutations; use `--full` for first orientation or changed contract digest. Manual edits must follow format and schema conventions, then run `calcit edit format`."
  :package |app
  :entries $ {} $ :default
    {} (:init-fn 'app.main/main!) (:reload-fn 'app.main/reload!) (:target :browser)
      :modules $ []
      :type-slots $ {} $ :dispatch-op 'app.types/Op
  :files $ {}
    'app.api $ %{} 'FileEntry
      :defs $ {}
        'DomScrollHost $ %{} 'CodeEntry
          :code $ quote $ deftrait DomScrollHost
            .scrollIntoView $ Fn DomScrollHost JsObject $ -> Unit
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'EventSourceHost $ %{} 'CodeEntry
          :code $ quote $ deftrait EventSourceHost
            .addEventListener $ Fn EventSourceHost String
              Fn JsObject (-> Unit) (:features :io :js-ffi :state)
              -> Unit
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'FetchResponseHost $ %{} 'CodeEntry
          :code $ quote $ deftrait FetchResponseHost (:status Number)
            .text $ Fn FetchResponseHost $ -> JsObject
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'HtmlVideoMediaHost $ %{} 'CodeEntry
          :code $ quote $ deftrait HtmlVideoMediaHost (:currentTime Number)
            .play $ Fn HtmlVideoMediaHost $ -> JsObject
            .scrollIntoView $ Fn HtmlVideoMediaHost JsObject $ -> Unit
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
            :writable $ #{} :currentTime
          :schema $ quote Trait
        'HttpReply $ %{} 'CodeEntry
          :code $ quote $ defstruct HttpReply (:status Number) (:body String)
          :schema $ quote StructDef
        'IframeBridgePayloadHost $ %{} 'CodeEntry
          :code $ quote $ deftrait IframeBridgePayloadHost (:type String) (:cardId String)
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'JsThenableHost $ %{} 'CodeEntry
          :code $ quote $ deftrait JsThenableHost
            .then $ Fn JsThenableHost
              Fn JsObject (-> Unit) (:features :io :js-ffi :state)
              Fn JsObject (-> Unit) (:features :io :js-ffi :state)
              -> JsObject
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'SseMessageEventHost $ %{} 'CodeEntry
          :code $ quote $ deftrait SseMessageEventHost (:data String)
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'UiCapturePayloadHost $ %{} 'CodeEntry
          :code $ quote $ deftrait UiCapturePayloadHost (:mode String) (:cardId String) (:zone String) (:slideIdx Number) (:slideTitle String) (:startSec Number) (:selectedText String) (:posX Number) (:posY Number)
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'UrlRouteHost $ %{} 'CodeEntry
          :code $ quote $ deftrait UrlRouteHost (:hasRoute Bool) (:col String) (:trailCsv String)
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'WindowMsgEventHost $ %{} 'CodeEntry
          :code $ quote $ deftrait WindowMsgEventHost (:data JsObject)
          :ffi $ {} (:backend :js) (:kind :external-object) (:target :browser)
          :schema $ quote Trait
        'apply-url-route-host! $ %{} 'CodeEntry
          :code $ quote $ defn apply-url-route-host! (r d!)
            when (.-hasRoute r)
              d! $ app.types/Op :apply-url-route (.-col r)
                split-tags $ .-trailCsv r
          :schema $ quote $ Fn UrlRouteHost
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
        'build-ai-prompt-text $ %{} 'CodeEntry
          :code $ quote $ defn build-ai-prompt-text (store target preset)
            let
                cid $ :card-id target
                card-opt $ find-card-by-id (:cards store) cid
                col-id $ match card-opt
                  (:some c) (:collection_id c)
                  (:none) (:selected-collection store)
                col-title $ match
                  find-col-by-id (:collections store) col-id
                  (:some col) (:title col)
                  (:none) |
                card-kind $ match card-opt
                  (:some c) (:kind c)
                  (:none) |card
                card-title $ match card-opt
                  (:some c) (:title c)
                  (:none) cid
                sidx $ :slide-idx target
                stitle $ :slide-title target
                ssec $ :start-sec target
                zone $ :zone target
                loc-line $ if (>= sidx 0)
                  str "|第 " (+ sidx 1) "| 节"
                    if (.blank? stitle) | $ str "| · " stitle
                    if (>= ssec 0)
                      str "| (" (fmt-sec-mm-ss ssec) "|)"
                      , |
                  cond
                      = zone |question
                      , "|核心追问 / 导读区 (question)"
                    (= zone |notes) "|配套讲义与推导区 (notes / markdown)"
                    (= zone |frame) "|Canvas 交互实验舞台 (frame)"
                    true "|整张卡片 (card)"
                col-line $ if (.blank? col-title) (str "|- 集合: `" col-id "|`") (str "|- 集合: `" col-id "|` (" col-title "|)")
                sel $ .trim $ :selected-text target
                sel-block $ if (.blank? sel) | $ let
                    quoted $ -> (.split sel "|\n")
                      map $ fn (line)
                        fn-type $ Fn String $ -> String
                        str "|  > " line
                      .join-string "|\n"
                  str "|\n- 选中内容:\n" quoted
                note $ .trim $ :user-note target
                note-line $ if (.blank? note) | $ str "|\n- 我的要求: " note
                tail-line $ cond
                    = preset |news-expand
                    str "|\n\n请围绕上述选中的焦点概念联网搜索补充背景与最新上下文，先用 `./bin/crawler-shell --json news search \"关键词\"` 检查库内相关历史新闻或专题卡片，再用 `./bin/crawler-shell --json news expand --item \"" cid "|\" --point \"焦点标题\" --takeaway \"核心结论\" --markdown-file /tmp/expand.md --related \"关联卡片ID\"` 挂载为该条目的焦点深挖卡片。"
                  (= preset |drill)
                    str "|\n\n请围绕上述定位与内容，在集合 `" col-id "|` 的父卡片 `--parent \"" cid "|\"` 下延伸一张深入讲解或 Canvas 交互子卡片（可先执行 `./bin/crawler-shell --json card get \"" cid "|\"` 读取上下文）。"
                  (= preset |refine) (str "|\n\n请先执行 `./bin/crawler-shell --json card get \"" cid "|\"` 查看当前卡片详情，针对上述定位区域进行补充或修订，并通过相同 `--id \"" cid "|\"` 原地更新。")
                  true $ str "|\n- 读取详情: `./bin/crawler-shell --json card get \"" cid "|\"`"
              str "|[crawler-shell 界面定位]\n" col-line "|\n- 卡片: `" cid "|` [" card-kind "|] 《" card-title "|》" "|\n- 区域: " loc-line sel-block note-line tail-line
          :schema $ quote $ Fn app.types/Store app.types/AiContextTarget String (-> String)
        'check-revision! $ %{} 'CodeEntry
          :code $ quote $ defn check-revision! (get-rev d!)
            send-http! |/api/revision |GET None $ fn (res)
              fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state) (:open :decode)
              match res
                (:err _) &unit
                (:ok reply)
                  when
                    and
                      >= (:status reply) 200
                      < (:status reply) 300
                    match
                      decode-revision $ :body reply
                      (:ok rev-wire)
                        when
                          not= (:revision rev-wire) (get-rev)
                          refresh-workspace! d! true
                      (:err _) &unit
          :schema $ quote $ Fn
            Fn (-> Number) (:features :state)
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'clear-focus-everywhere! $ %{} 'CodeEntry
          :code $ quote $ defn clear-focus-everywhere! (d!)
            d! $ app.types/Op :clear-ai-target
            send-http! |/api/focus |DELETE None $ fn (_res)
              fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
              , &unit
          :schema $ quote $ Fn
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'copy-to-clipboard! $ %{} 'CodeEntry
          :code $ quote $ defn copy-to-clipboard! (text on-done)
            let
                copy-fn $ js-cast copyTextToClipboard $ Fn String
                  Fn Bool (-> Unit) (:features :io :js-ffi :state)
                  -> Unit
              copy-fn text on-done
          :schema $ quote $ Fn String
            Fn Bool (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
        'decode-revision $ %{} 'CodeEntry
          :code $ quote $ defn decode-revision (raw)
            let?
                parsed $ json:parse raw
              try-decode-map-as parsed app.types/RevisionWire
          :schema $ quote $ Fn String
            -> $ Result app.types/RevisionWire String
            :open :decode
        'decode-workspace $ %{} 'CodeEntry
          :code $ quote $ defn decode-workspace (raw)
            let?
                parsed $ json:parse raw
              try-decode-map-as parsed app.types/WorkspacePayload
          :schema $ quote $ Fn String
            -> $ Result app.types/WorkspacePayload String
            :open :decode
        'find-card-by-id $ %{} 'CodeEntry
          :code $ quote $ defn find-card-by-id (cards cid)
            find cards $ fn (c)
              fn-type $ Fn app.types/CardItem $ -> Bool
              = (:id c) cid
          :schema $ quote $ Fn (List app.types/CardItem) String
            -> $ Option app.types/CardItem
        'find-col-by-id $ %{} 'CodeEntry
          :code $ quote $ defn find-col-by-id (cols cid)
            find cols $ fn (c)
              fn-type $ Fn app.types/CollectionItem $ -> Bool
              = (:id c) cid
          :schema $ quote $ Fn (List app.types/CollectionItem) String
            -> $ Option app.types/CollectionItem
        'fmt-sec-mm-ss $ %{} 'CodeEntry
          :code $ quote $ defn fmt-sec-mm-ss (sec)
            let
                total $ .floor sec
                mins $ .floor $ / total 60
                rem $ &number:rem total 60
                pad2 $ fn (n)
                  fn-type $ Fn Number $ -> String
                  if (< n 10) (str |0 n) (str n)
              str (pad2 mins) |: $ pad2 rem
          :schema $ quote $ Fn Number (-> String)
        'handle-iframe-bridge-payload! $ %{} 'CodeEntry
          :code $ quote $ defn handle-iframe-bridge-payload! (payload d!)
            when
              and
                = (.-type payload) |crawler-shell:navigate
                not $ .blank? $ .-cardId payload
              d! $ app.types/Op :navigate-card $ Some (.-cardId payload)
          :schema $ quote $ Fn IframeBridgePayloadHost
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
        'handle-ui-capture-host! $ %{} 'CodeEntry
          :code $ quote $ defn handle-ui-capture-host! (p get-store d!)
            let
                cur-store $ get-store
                mode $ .-mode p
                is-alt? $ = mode |alt-click
                target $ app.types/AiContextTarget :active? true :expanded? true :float-open? (not is-alt?) :pos-x (.-posX p) :pos-y (.-posY p) :mode mode :card-id (.-cardId p) :zone (.-zone p) :slide-idx (.-slideIdx p) :slide-title (.-slideTitle p) :start-sec (.-startSec p) :selected-text (.-selectedText p) :user-note
                  :user-note $ :ai-target cur-store
                  , :copied-tip |
              if is-alt? (target-and-copy! cur-store target |locate true "|✓ Option+点击：已复制定位到剪贴板并同步至 CLI focus" d!) (target-and-copy! cur-store target |locate false "|已捕获选区并同步至 CLI focus，点击按钮可复制提示词" d!)
          :schema $ quote $ Fn UiCapturePayloadHost
            Fn (-> app.types/Store) (:features :state)
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'handle-window-msg-event! $ %{} 'CodeEntry
          :code $ quote $ defn handle-window-msg-event! (ev d!)
            match
              try-js-cast (.-data ev) IframeBridgePayloadHost
              (:none) &unit
              (:some payload) (handle-iframe-bridge-payload! payload d!)
          :schema $ quote $ Fn WindowMsgEventHost
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
        'make-button-target $ %{} 'CodeEntry
          :code $ quote $ defn make-button-target (card-id zone slide-idx slide-title start-sec snippet)
            app.types/AiContextTarget :active? true :expanded? true :float-open? false :pos-x 24 :pos-y 24 :mode |button :card-id card-id :zone zone :slide-idx slide-idx :slide-title slide-title :start-sec start-sec :selected-text snippet :user-note | :copied-tip |
          :schema $ quote $ Fn String String Number String Number String (-> app.types/AiContextTarget)
        'md->html $ %{} 'CodeEntry
          :code $ quote $ defn md->html (raw)
            if (.blank? raw) | $ let
                render-fn $ js-cast renderMarkdownHtml $ Fn String (-> String)
              render-fn raw
          :schema $ quote $ Fn String (-> String) (:features :js-ffi)
        'refresh-workspace! $ %{} 'CodeEntry
          :code $ quote $ defn refresh-workspace! (d! silent?)
            when (not silent?)
              d! $ app.types/Op :set-loading true
            send-http! |/api/workspace |GET None $ fn (res)
              fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state) (:open :decode)
              match res
                (:err err)
                  when (not silent?)
                    d! $ app.types/Op :set-loading false
                    d! $ app.types/Op :set-notice $ str "|连接后端失败: " err
                (:ok reply)
                  if
                    and
                      >= (:status reply) 200
                      < (:status reply) 300
                    match
                      decode-workspace $ :body reply
                      (:ok payload)
                        let
                            read-fn $ js-cast readUrlRouteHash $ Fn (-> JsObject)
                            init-route-opt $ if silent? None $ Some (read-fn)
                          d! $ app.types/Op :apply-workspace payload
                          match init-route-opt
                            (:none) &unit
                            (:some raw-route)
                              match (try-js-cast raw-route UrlRouteHost)
                                (:none) &unit
                                (:some r) (apply-url-route-host! r d!)
                          when (not silent?)
                            d! $ app.types/Op :set-notice |
                      (:err decode-err)
                        do
                          d! $ app.types/Op :set-loading false
                          d! $ app.types/Op :set-notice $ str "|解码工作台数据失败: " decode-err
                    do
                      d! $ app.types/Op :set-loading false
                      d! $ app.types/Op :set-notice $ str "|后端返回错误 (" (:status reply) "|): " (:body reply)
          :schema $ quote $ Fn
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            , Bool (-> Unit) (:features :io :js-ffi :state) (:open :decode)
        'remove-card! $ %{} 'CodeEntry
          :code $ quote $ defn remove-card! (card-id d!)
            let
                url $ str |/api/cards/ card-id
              send-http! url |DELETE None $ fn (res)
                fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
                match res
                  (:err err)
                    d! $ app.types/Op :set-notice $ str "|删除卡片失败: " err
                  (:ok _)
                    do
                      d! $ app.types/Op :focus-card None
                      d! $ app.types/Op :navigate-back
                      refresh-workspace! d! true
          :schema $ quote $ Fn String
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'scroll-element-into-view! $ %{} 'CodeEntry
          :code $ quote $ defn scroll-element-into-view! (dom-id)
            match
              try-js $ match
                js-ffi.browser/query-selector $ str |# dom-id
                (:none) &unit
                (:some el)
                  let
                      node $ js-cast el DomScrollHost
                    node .scrollIntoView $ js-object (:behavior |smooth) (:block |start)
                    , &unit
              (:err _) &unit
              (:ok _) &unit
          :schema $ quote $ Fn String (-> Unit) (:features :js-ffi)
        'scroll-pane-into-view! $ %{} 'CodeEntry
          :code $ quote $ defn scroll-pane-into-view! (dom-id)
            let
                f $ js-cast scrollPaneIntoViewSmooth $ Fn String (-> Unit)
              f dom-id
          :schema $ quote $ Fn String (-> Unit) (:features :js-ffi)
        'seek-and-scroll-video! $ %{} 'CodeEntry
          :code $ quote $ defn seek-and-scroll-video! (dom-id seconds play? scroll?)
            let
                f $ js-cast seekVideoDeferred $ Fn String Number Bool Bool (-> Unit)
              f dom-id seconds play? scroll?
          :schema $ quote $ Fn String Number Bool Bool (-> Unit) (:features :js-ffi)
        'seek-video-element! $ %{} 'CodeEntry
          :code $ quote $ defn seek-video-element! (dom-id seconds play?) (seek-and-scroll-video! dom-id seconds play? false)
          :schema $ quote $ Fn String Number Bool (-> Unit) (:features :js-ffi)
        'send-http! $ %{} 'CodeEntry
          :code $ quote $ defn send-http! (url method body-opt on-done)
            match
              try-js $ let
                  headers-obj $ js-object $ |Content-Type |application/json
                  init-obj $ match body-opt
                    (:some body-str)
                      js-object (:method method) (:headers headers-obj) (:body body-str)
                    (:none)
                      js-object (:method method) (:headers headers-obj)
                  fetch-p $ js-cast (js/fetch url init-obj) JsThenableHost
                  on-fetch-ok $ fn (raw-resp)
                    fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state) (:open :decode)
                    let
                        resp $ js-cast raw-resp FetchResponseHost
                        st $ .-status resp
                        text-p $ js-cast (resp .text) JsThenableHost
                        on-text-ok $ fn (raw-text)
                          fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state) (:open :decode)
                          match (try-decode-map-as raw-text String)
                            (:err msg)
                              on-done $ Result :err msg
                            (:ok text)
                              on-done $ Result :ok $ HttpReply :status st :body text
                        on-text-err $ fn (err-obj)
                          fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state)
                          on-done $ Result :err $ str err-obj
                      text-p .then on-text-ok on-text-err
                      , &unit
                  on-fetch-err $ fn (err-obj)
                    fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state)
                    on-done $ Result :err $ str err-obj
                fetch-p .then on-fetch-ok on-fetch-err
                , &unit
              (:err err-msg)
                on-done $ Result :err err-msg
              (:ok _) &unit
          :schema $ quote $ Fn String String (Option String)
            Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'split-tags $ %{} 'CodeEntry
          :code $ quote $ defn split-tags (raw)
            -> (.split raw |,)
              map $ fn (item)
                fn-type $ Fn String $ -> String
                .trim item
              filter $ fn (item)
                fn-type $ Fn String $ -> Bool
                not $ .blank? item
          :schema $ quote $ Fn String
            -> $ List String
        'submit-collection! $ %{} 'CodeEntry
          :code $ quote $ defn submit-collection! (form d!)
            if
              .blank? $ .trim $ :title form
              d! $ app.types/Op :set-notice "|请填写集合标题"
              let
                  topic-clean $ .trim $ :topic form
                  kind-clean $ if
                    = (:kind form) |news
                    , |news |topic
                  wire $ app.types/CreateCollectionWire :title
                    .trim $ :title form
                    , :topic
                      if (.blank? topic-clean) |general topic-clean
                      , :kind kind-clean :summary
                        .trim $ :summary form
                        , :tags
                          split-tags $ :tags form
                          , :status |active
                  body $ json-stringify $ encode-map-as wire app.types/CreateCollectionWire
                send-http! |/api/collections |POST (Some body)
                  fn (res)
                    fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
                    match res
                      (:err err)
                        d! $ app.types/Op :set-notice $ str "|创建集合失败: " err
                      (:ok reply)
                        if
                          and
                            >= (:status reply) 200
                            < (:status reply) 300
                          do
                            d! $ app.types/Op :reset-col-form
                            d! $ app.types/Op :set-notice "|集合已创建"
                            refresh-workspace! d! true
                          d! $ app.types/Op :set-notice $ str "|创建集合失败: " (:body reply)
          :schema $ quote $ Fn app.types/NewCollectionForm
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'submit-quick-card! $ %{} 'CodeEntry
          :code $ quote $ defn submit-quick-card! (collection-id form d!)
            cond
                or (.blank? collection-id) (= collection-id |all) (= collection-id |news-hub)
                d! $ app.types/Op :set-notice "|请先在左侧选择一个具体集合或新闻频道"
              (.blank? (.trim (:title form)))
                d! $ app.types/Op :set-notice "|请填写知识点标题"
              (.blank? (.trim (:content form)))
                d! $ app.types/Op :set-notice "|请填写核心内容（笔记正文 / HTML 源码 / 链接 URL）"
              true $ let
                  kind $ :kind form
                  content $ :content form
                  extra $ .trim $ :extra form
                  pid-clean $ .trim $ :parent-id form
                  q-clean $ .trim $ :question form
                  n-clean $ .trim $ :notes form
                  wire $ app.types/CreateCardWire :collection_id collection-id :parent_id
                    if (.blank? pid-clean) None $ Some pid-clean
                    , :question
                      if (.blank? q-clean) None $ Some q-clean
                      , :notes
                        if (.blank? n-clean) None $ Some n-clean
                        , :title
                          .trim $ :title form
                          , :source_agent |web-explorer :tags
                            split-tags $ :tags form
                            , :pinned false :kind kind :markdown
                              if (= kind |note) (Some content) None
                              , :inline_html
                                if (= kind |frame) (Some content) None
                                , :height_px
                                  if (= kind |frame)
                                    Some $ :height-px form
                                    , None
                                  , :summary
                                    if (= kind |frame) (Some extra) None
                                    , :link_url
                                      if (= kind |link)
                                        Some $ .trim content
                                        , None
                                      , :excerpt $ if (= kind |link) (Some extra) None
                  body $ json-stringify $ encode-map-as wire app.types/CreateCardWire
                send-http! |/api/cards |POST (Some body)
                  fn (res)
                    fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
                    match res
                      (:err err)
                        d! $ app.types/Op :set-notice $ str "|保存知识点失败: " err
                      (:ok reply)
                        if
                          and
                            >= (:status reply) 200
                            < (:status reply) 300
                          do
                            d! $ app.types/Op :reset-card-form
                            d! $ app.types/Op :set-notice "|新知识点已接入知识脉络树"
                            refresh-workspace! d! true
                          d! $ app.types/Op :set-notice $ str "|保存知识点失败: " (:body reply)
          :schema $ quote $ Fn String app.types/NewCardForm
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'subscribe-iframe-bridge! $ %{} 'CodeEntry
          :code $ quote $ defn subscribe-iframe-bridge! (d!)
            js/window.addEventListener |message $ fn (raw-ev)
              fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state)
              match (try-js-cast raw-ev WindowMsgEventHost)
                (:none) &unit
                (:some ev) (handle-window-msg-event! ev d!)
            , &unit
          :schema $ quote $ Fn
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
        'subscribe-live-events! $ %{} 'CodeEntry
          :code $ quote $ defn subscribe-live-events! (is-auto-sync? get-rev d!)
            match
              try-js $ let
                  es $ js-cast (calcit.js/new js/EventSource |/api/events) EventSourceHost
                es .addEventListener |revision $ fn (raw-ev)
                  fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state) (:open :decode)
                  when (is-auto-sync?)
                    let
                        ev $ js-cast raw-ev SseMessageEventHost
                      match
                        decode-revision $ .-data ev
                        (:ok rev-wire)
                          when
                            not= (:revision rev-wire) (get-rev)
                            refresh-workspace! d! true
                        (:err _) &unit
                , &unit
              (:err _) &unit
              (:ok _) &unit
          :schema $ quote $ Fn
            Fn (-> Bool) (:features :state)
            Fn (-> Number) (:features :state)
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'subscribe-nav-and-shortcuts! $ %{} 'CodeEntry
          :code $ quote $ defn subscribe-nav-and-shortcuts! (d!)
            let
                install-fn $ js-cast installNavigationAndShortcuts $ Fn
                  Fn String Number String (-> Unit) (:features :io :js-ffi :state)
                  Fn (-> Unit) (:features :io :js-ffi :state)
                  Fn String String (-> Unit) (:features :io :js-ffi :state)
                  , String (-> Unit)
                on-nav $ fn (card-id pane-depth origin-card-id)
                  fn-type $ Fn String Number String (-> Unit) (:features :io :js-ffi :state)
                  if (>= pane-depth 0)
                    do
                      d! $ app.types/Op :open-at-depth (+ pane-depth 1) card-id
                      scroll-pane-into-view! $ str |pane-col- card-id
                    if
                      and
                        not $ .blank? origin-card-id
                        not= origin-card-id card-id
                      do
                        d! $ app.types/Op :open-pair origin-card-id card-id
                        scroll-pane-into-view! $ str |pane-col- card-id
                      do
                        d! $ app.types/Op :navigate-card $ Some card-id
                        scroll-pane-into-view! $ str |pane-col- card-id
                on-esc $ fn ()
                  fn-type $ Fn (-> Unit) (:features :io :js-ffi :state)
                  d! $ app.types/Op :escape-ui
                on-hash $ fn (col trail-csv)
                  fn-type $ Fn String String (-> Unit) (:features :io :js-ffi :state)
                  d! $ app.types/Op :apply-url-route col $ split-tags trail-csv
              install-fn on-nav on-esc on-hash |cs-global-search
          :schema $ quote $ Fn
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
        'subscribe-ui-context-capture! $ %{} 'CodeEntry
          :code $ quote $ defn subscribe-ui-context-capture! (get-store d!)
            let
                install-fn $ js-cast installUiContextCapture $ Fn
                  Fn JsObject (-> Unit) (:features :io :js-ffi :state)
                  Fn (-> Unit) (:features :io :js-ffi :state)
                  -> Unit
                on-capture $ fn (raw)
                  fn-type $ Fn JsObject (-> Unit) (:features :io :js-ffi :state) (:open :decode)
                  match (try-js-cast raw UiCapturePayloadHost)
                    (:none) &unit
                    (:some p) (handle-ui-capture-host! p get-store d!)
                on-clear-float $ fn ()
                  fn-type $ Fn (-> Unit) (:features :io :js-ffi :state)
                  d! $ app.types/Op :hide-ai-float
              install-fn on-capture on-clear-float
          :schema $ quote $ Fn
            Fn (-> app.types/Store) (:features :state)
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'sync-focus-to-server! $ %{} 'CodeEntry
          :code $ quote $ defn sync-focus-to-server! (store target)
            let
                cid $ :card-id target
                card-opt $ find-card-by-id (:cards store) cid
                col-id $ match card-opt
                  (:some c) (:collection_id c)
                  (:none) (:selected-collection store)
                col-title $ match
                  find-col-by-id (:collections store) col-id
                  (:some col) (:title col)
                  (:none) |
                card-kind $ match card-opt
                  (:some c) (:kind c)
                  (:none) |
                card-title $ match card-opt
                  (:some c) (:title c)
                  (:none) |
                wire $ app.types/SetFocusWire :mode (:mode target) :collection_id col-id :collection_title col-title :card_id cid :card_kind card-kind :card_title card-title :zone (:zone target) :slide_index (:slide-idx target) :slide_title (:slide-title target) :start_sec (:start-sec target) :selected_text (:selected-text target) :user_note $ :user-note target
                body $ json-stringify $ encode-map-as wire app.types/SetFocusWire
              send-http! |/api/focus |POST (Some body)
                fn (_res)
                  fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
                  , &unit
          :schema $ quote $ Fn app.types/Store app.types/AiContextTarget (-> Unit) (:features :io :js-ffi :state) (:open :decode)
        'sync-url-hash! $ %{} 'CodeEntry
          :code $ quote $ defn sync-url-hash! (store)
            let
                write-fn $ js-cast writeUrlRouteHash $ Fn String String (-> Unit)
                trail-csv $ .join-string (:pane-trail store) |,
              write-fn (:selected-collection store) trail-csv
          :schema $ quote $ Fn app.types/Store (-> Unit) (:features :js-ffi)
        'target-and-copy! $ %{} 'CodeEntry
          :code $ quote $ defn target-and-copy! (store target preset copy? tip-msg d!)
            let
                merged-note $ if
                  .blank? $ :user-note target
                  :user-note $ :ai-target store
                  :user-note target
                eff-mode $ if (= preset |news-expand) |news-expand $ :mode target
                eff-target $ -> target (assoc :user-note merged-note) (assoc :mode eff-mode)
              d! $ app.types/Op :set-ai-target eff-target
              sync-focus-to-server! store eff-target
              when copy? $ let
                  prompt-str $ build-ai-prompt-text store eff-target preset
                copy-to-clipboard! prompt-str $ fn (ok?)
                  fn-type $ Fn Bool (-> Unit) (:features :io :js-ffi :state)
                  d! $ app.types/Op :set-ai-copied-tip $ if ok? tip-msg "|复制受浏览器限制，但已同步至 `./bin/crawler-shell focus`！"
          :schema $ quote $ Fn app.types/Store app.types/AiContextTarget String Bool String
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
        'toggle-pin! $ %{} 'CodeEntry
          :code $ quote $ defn toggle-pin! (card-id next-pinned? d!)
            let
                wire $ app.types/PinWire :pinned next-pinned?
                body $ json-stringify $ encode-map-as wire app.types/PinWire
                url $ str |/api/cards/ card-id |/pin
              send-http! url |PATCH (Some body)
                fn (res)
                  fn-type $ Fn (Result HttpReply String) (-> Unit) (:features :io :js-ffi :state)
                  match res
                    (:err err)
                      d! $ app.types/Op :set-notice $ str "|更新置顶状态失败: " err
                    (:ok _) (refresh-workspace! d! true)
          :schema $ quote $ Fn String Bool
            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
            -> Unit
            :features :io :js-ffi :state
            :open :decode
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.api $ :require
          |../md_bridge.mjs :refer $ renderMarkdownHtml copyTextToClipboard installUiContextCapture scrollPaneIntoViewSmooth seekVideoDeferred readUrlRouteHash writeUrlRouteHash installNavigationAndShortcuts
    'app.comp.container $ %{} 'FileEntry
      :defs $ {}
        'all-news-items-in-scope $ %{} 'CodeEntry
          :code $ quote $ defn all-news-items-in-scope (all-cols all-cards selected-col)
            let
                news-cols $ filter all-cols $ fn (c)
                  fn-type $ Fn app.types/CollectionItem $ -> Bool
                  = (:kind c) |news
                news-col-set $ foldl news-cols (#{})
                  fn (acc nc)
                    fn-type $ Fn (Set String) app.types/CollectionItem $ -> (Set String)
                    include acc $ :id nc
                channel-cards $ filter all-cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  if (= selected-col |news-hub)
                    includes? news-col-set $ :collection_id c
                    = (:collection_id c) selected-col
                digest-roots $ filter channel-cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  .blank? $ :parent_id c
                digest-root-set $ foldl digest-roots (#{})
                  fn (acc dr)
                    fn-type $ Fn (Set String) app.types/CardItem $ -> (Set String)
                    include acc $ :id dr
                news-items $ filter channel-cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  includes? digest-root-set $ :parent_id c
              if (empty? news-items) digest-roots news-items
          :schema $ quote $ Fn (List app.types/CollectionItem) (List app.types/CardItem) String
            -> $ List app.types/CardItem
        'ascii-lower $ %{} 'CodeEntry
          :code $ quote $ defn ascii-lower (s)
            -> s (.replace |A |a) (.replace |B |b) (.replace |C |c) (.replace |D |d) (.replace |E |e) (.replace |F |f) (.replace |G |g) (.replace |H |h) (.replace |I |i) (.replace |J |j) (.replace |K |k) (.replace |L |l) (.replace |M |m) (.replace |N |n) (.replace |O |o) (.replace |P |p) (.replace |Q |q) (.replace |R |r) (.replace |S |s) (.replace |T |t) (.replace |U |u) (.replace |V |v) (.replace |W |w) (.replace |X |x) (.replace |Y |y) (.replace |Z |z)
          :schema $ quote $ Fn String (-> String)
        'build-outline-entries $ %{} 'CodeEntry
          :code $ quote $ defn build-outline-entries (scoped-cards)
            let
                roots $ root-cards-of scoped-cards
              foldl roots ([])
                fn (acc r)
                  fn-type $ Fn (List app.types/TreeFlatEntry) app.types/CardItem $ -> (List app.types/TreeFlatEntry)
                  concat acc $ flatten-subtree scoped-cards r 0
          :schema $ quote $ Fn (List app.types/CardItem)
            -> $ List app.types/TreeFlatEntry
        'card-matches? $ %{} 'CodeEntry
          :code $ quote $ defn card-matches? (card selected-col selected-kind query)
            let
                col-ok? $ or (= selected-col |all) (= selected-col |news-hub)
                  = (:collection_id card) selected-col
                kind-ok? $ or (= selected-kind |all)
                  = (:kind card) selected-kind
                q $ .trim query
                search-ok? $ if (.blank? q) true $ or
                  ci-includes? (:title card) q
                  ci-includes? (:question card) q
                  ci-includes? (:notes card) q
                  ci-includes? (:markdown card) q
                  ci-includes? (:summary card) q
                  ci-includes? (:caption card) q
                  ci-includes? (:id card) q
                  ci-includes? (:date_key card) q
                  any? (:tags card)
                    fn (t)
                      fn-type $ Fn String $ -> Bool
                      ci-includes? t q
              and col-ok? $ and kind-ok? search-ok?
          :schema $ quote $ Fn app.types/CardItem String String String (-> Bool)
        'card-preview-text $ %{} 'CodeEntry
          :code $ quote $ defn card-preview-text (card)
            cond
                not $ .blank? $ :question card
                :question card
              (not (.blank? (:summary card)))
                :summary card
              (not (.blank? (:markdown card)))
                :markdown card
              (not (.blank? (:notes card)))
                :notes card
              (not (.blank? (:caption card)))
                :caption card
              true $ :excerpt card
          :schema $ quote $ Fn app.types/CardItem (-> String)
        'card-provenance-badge $ %{} 'CodeEntry
          :code $ quote $ defn card-provenance-badge (all-cols current-col-id target-card)
            let
                dk $ .trim $ :date_key target-card
              if
                = (:collection_id target-card) current-col-id
                , dk $ let
                    col-label $ match
                      find-collection all-cols $ :collection_id target-card
                      (:some col)
                        truncate-preview (:title col) 14
                      (:none) (:collection_id target-card)
                  if (.blank? dk) col-label $ str col-label "| · " dk
          :schema $ quote $ Fn (List app.types/CollectionItem) String app.types/CardItem (-> String)
        'cards-in-collection $ %{} 'CodeEntry
          :code $ quote $ defn cards-in-collection (cards col-id)
            if (= col-id |all) cards $ filter cards $ fn (c)
              fn-type $ Fn app.types/CardItem $ -> Bool
              = (:collection_id c) col-id
          :schema $ quote $ Fn (List app.types/CardItem) String
            -> $ List app.types/CardItem
        'children-of $ %{} 'CodeEntry
          :code $ quote $ defn children-of (all-cards parent-id)
            filter all-cards $ fn (c)
              fn-type $ Fn app.types/CardItem $ -> Bool
              = (:parent_id c) parent-id
          :schema $ quote $ Fn (List app.types/CardItem) String
            -> $ List app.types/CardItem
        'ci-includes? $ %{} 'CodeEntry
          :code $ quote $ defn ci-includes? (hay needle)
            if (.blank? needle) true $ .includes? (ascii-lower hay) (ascii-lower needle)
          :schema $ quote $ Fn String String (-> Bool)
        'collection-group-key $ %{} 'CodeEntry
          :code $ quote $ defn collection-group-key (col)
            if
              = (:status col) |pinned
              , |pinned $ if
                .blank? $ :topic col
                , |general $ :topic col
          :schema $ quote $ Fn app.types/CollectionItem (-> String)
        'collection-matches? $ %{} 'CodeEntry
          :code $ quote $ defn collection-matches? (col selected-dom query)
            let
                gk $ collection-group-key col
                dom-ok? $ or (= selected-dom |all) (= gk selected-dom)
                q $ .trim query
                search-ok? $ if (.blank? q) true $ or
                  ci-includes? (:title col) q
                  ci-includes? (:summary col) q
                  ci-includes? (:id col) q
                  ci-includes? (:topic col) q
                  ci-includes? (topic-group-title gk) q
                  any? (:tags col)
                    fn (tag)
                      fn-type $ Fn String $ -> Bool
                      ci-includes? tag q
              and dom-ok? search-ok?
          :schema $ quote $ Fn app.types/CollectionItem String String (-> Bool)
        'comp-container $ %{} 'CodeEntry
          :code $ quote $ defcomp comp-container (reel on-control)
            let
                store $ :store reel
                states $ :states store
                all-cards $ :cards store
                selected-col $ :selected-collection store
                selected-kind $ :selected-kind store
                query $ :search-query store
                trail $ :pane-trail store
                trail-len $ count trail
                active-col-opt $ if
                  or (= selected-col |all) (= selected-col |news-hub)
                  , None $ find-collection (:collections store) selected-col
                scoped-cards $ cards-in-collection all-cards selected-col
                outline-entries $ build-outline-entries scoped-cards
                active-card-opt $ match (:active-card-id store)
                  (:none) None
                  (:some aid) (find-card all-cards aid)
                filtered-flat $ filter all-cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  card-matches? c selected-col selected-kind query
                nonces $ :frame-nonces store
                focused-opt $ match (:focused-card-id store)
                  (:none) None
                  (:some cid) (find-card all-cards cid)
              div
                {} $ :class-name style/shell-layout
                if (:sidebar-open? store) (render-sidebar store outline-entries)
                  div $ {} $ :style
                    {} $ :width |0px
                div
                  {} $ :class-name style/main-area
                  render-topbar store active-col-opt active-card-opt
                  if
                    :open? $ :card-form store
                    render-card-drawer selected-col (:card-form store) all-cards
                    div $ {} $ :style
                      {} $ :height |0px
                  list->
                    {} $ :style $ {} (:height |100%) (:min-height |0) (:min-width |0) (:overflow :hidden)
                    [] $ cond
                        and (:loading? store) (empty? all-cards)
                        [] |stage:skeleton $ render-skeleton-overview
                      (empty? trail)
                        []
                          str |stage:overview: selected-col |: (:selected-domain store) |: $ if
                            .blank? $ .trim query
                            , |browse |search
                          render-overview-grid-stage store active-col-opt scoped-cards filtered-flat
                      true $ [] |stage:panes $ div
                        {} (:id |panes-track) (:class-name style/panes-track)
                        render-topic-root-pane store active-col-opt scoped-cards filtered-flat
                        list->
                          {} $ :style $ {} (:display :flex) (:flex-direction :row) (:align-items :stretch) (:gap |16px) (:flex-shrink |0)
                          map-indexed trail $ fn (p-idx cid)
                            fn-type $ Fn Number String $ -> (Tuple String respo.schema/Element)
                            let
                                next-open-opt $ if
                                  < (+ p-idx 1) trail-len
                                  nth trail $ + p-idx 1
                                  , None
                              [] cid $ match (find-card all-cards cid)
                                (:some c) (render-reading-card-pane store c p-idx next-open-opt)
                                (:none)
                                  span $ {}
                        div $ {} (:aria-hidden |true)
                          :style $ {} (:flex "|0 0 50vw") (:min-width |50vw) (:height |1px) (:pointer-events :none)
                match focused-opt
                  (:some focused-card)
                    render-focus-modal store focused-card $ .unwrap-or
                      get nonces $ :id focused-card
                      , 0
                  (:none)
                    span $ {}
                render-ai-selection-float store
                render-ai-context-dock store
                if dev?
                  Some $ comp-typed-reel (>> states :reel) reel ({}) on-control
                  , None
          :schema $ quote $ Fn (reel.typed/State app.types/Op app.types/Store)
            Fn reel.typed/Control (-> Unit) (:features :io :state)
            -> respo.schema/Component
            :features :io :js-ffi :state
            :open :decode
        'count-news-by-date $ %{} 'CodeEntry
          :code $ quote $ defn count-news-by-date (items)
            foldl items ({})
              fn (acc c)
                fn-type $ Fn (Map String Number) app.types/CardItem $ -> (Map String Number)
                let
                    dk $ .trim $ :date_key c
                  if (.blank? dk) acc $ assoc acc dk $ + 1
                    .unwrap-or (get acc dk) 0
          :schema $ quote $ Fn (List app.types/CardItem)
            -> $ Map String Number
        'count-tag-occurrences $ %{} 'CodeEntry
          :code $ quote $ defn count-tag-occurrences (items target-lower)
            foldl items 0 $ fn (acc item)
              fn-type $ Fn Number app.types/CardItem $ -> Number
              let
                  hit? $ any? (:tags item)
                    fn (t)
                      fn-type $ Fn String $ -> Bool
                      =
                        ascii-lower $ .trim t
                        , target-lower
                if hit? (+ acc 1) acc
          :schema $ quote $ Fn (List app.types/CardItem) String (-> Number)
        'find-card $ %{} 'CodeEntry
          :code $ quote $ defn find-card (cards card-id)
            find cards $ fn (c)
              fn-type $ Fn app.types/CardItem $ -> Bool
              = (:id c) card-id
          :schema $ quote $ Fn (List app.types/CardItem) String
            -> $ Option app.types/CardItem
        'find-collection $ %{} 'CodeEntry
          :code $ quote $ defn find-collection (collections col-id)
            find collections $ fn (c)
              fn-type $ Fn app.types/CollectionItem $ -> Bool
              = (:id c) col-id
          :schema $ quote $ Fn (List app.types/CollectionItem) String
            -> $ Option app.types/CollectionItem
        'flatten-subtree $ %{} 'CodeEntry
          :code $ quote $ defn flatten-subtree (scoped-cards node depth)
            let
                self-entry $ app.types/TreeFlatEntry :card node :depth depth
                kids $ if (>= depth 24) ([])
                  children-of scoped-cards $ :id node
              foldl kids ([] self-entry)
                fn (acc child)
                  fn-type $ Fn (List app.types/TreeFlatEntry) app.types/CardItem $ -> (List app.types/TreeFlatEntry)
                  concat acc $ flatten-subtree scoped-cards child $ + depth 1
          :schema $ quote $ Fn (List app.types/CardItem) app.types/CardItem Number
            -> $ List app.types/TreeFlatEntry
        'format-mm-ss $ %{} 'CodeEntry
          :code $ quote $ defn format-mm-ss (sec)
            let
                total $ .floor sec
                mins $ .floor $ / total 60
                rem $ &number:rem total 60
                pad2 $ fn (n)
                  fn-type $ Fn Number $ -> String
                  if (< n 10) (str |0 n) (str n)
              str (pad2 mins) |: $ pad2 rem
          :schema $ quote $ Fn Number (-> String)
        'frame-src-with-nonce $ %{} 'CodeEntry
          :code $ quote $ defn frame-src-with-nonce (url nonce expanded?)
            let
                mode $ if expanded? |fullscreen |card
              if (<= nonce 0) (str url |?mode= mode |&theme=gray) (str url |?mode= mode |&theme=gray&r= nonce)
          :schema $ quote $ Fn String Number Bool (-> String)
        'is-chapter-head-slide? $ %{} 'CodeEntry
          :code $ quote $ defn is-chapter-head-slide? (idx slide)
            let
                t $ :title slide
              or (= idx 0)
                not $ .includes? t "|("
                .includes? t "|(1/"
          :schema $ quote $ Fn Number app.types/SlideItem (-> Bool)
        'is-generic-tag? $ %{} 'CodeEntry
          :code $ quote $ defn is-generic-tag? (tag)
            let
                tl $ ascii-lower $ .trim tag
              or (.blank? tl) (= tl "|视频讲义") (= tl "|讲义分章") (= tl "|章节目录") (= tl "|配套讲义") (= tl |daily-digest) (= tl |news)
          :schema $ quote $ Fn String (-> Bool)
        'kind-label $ %{} 'CodeEntry
          :code $ quote $ defn kind-label (kind)
            cond
                = kind |deck
                , "|图文讲义"
              (= kind |frame) "|交互实验"
              (= kind |image) "|图解"
              (= kind |video) "|视频"
              (= kind |note) "|正文"
              (= kind |link) "|文献"
              true kind
          :schema $ quote $ Fn String (-> String)
        'ordered-group-keys $ %{} 'CodeEntry
          :code $ quote $ defn ordered-group-keys (cols)
            let
                raw $ unique-group-keys cols
                canonical $ [] |pinned |mathematics |physics |programming-languages |web-and-graphics |3d-graphics |systems-and-ai |interdisciplinary |visual-canvas
                in-canon $ filter canonical $ fn (k)
                  fn-type $ Fn String $ -> Bool
                  any? raw $ fn (r)
                    fn-type $ Fn String $ -> Bool
                    = r k
                extras $ filter raw $ fn (r)
                  fn-type $ Fn String $ -> Bool
                  not $ any? canonical $ fn (k)
                    fn-type $ Fn String $ -> Bool
                    = k r
              concat in-canon extras
          :schema $ quote $ Fn (List app.types/CollectionItem)
            -> $ List String
        'pad-order-num $ %{} 'CodeEntry
          :code $ quote $ defn pad-order-num (n)
            if (< n 10) (str |0 n) (str n)
          :schema $ quote $ Fn Number (-> String)
        'related-cards-of $ %{} 'CodeEntry
          :code $ quote $ defn related-cards-of (all-cards card)
            let
                cid $ :id card
                explicit $ :related_ids card
              filter all-cards $ fn (other)
                fn-type $ Fn app.types/CardItem $ -> Bool
                and
                  not= (:id other) cid
                  or
                    any? explicit $ fn (rid)
                      fn-type $ Fn String $ -> Bool
                      = rid $ :id other
                    any? (:related_ids other)
                      fn (rid)
                        fn-type $ Fn String $ -> Bool
                        = rid cid
          :schema $ quote $ Fn (List app.types/CardItem) app.types/CardItem
            -> $ List app.types/CardItem
        'render-ai-context-dock $ %{} 'CodeEntry
          :code $ quote $ defn render-ai-context-dock (store)
            let
                target $ :ai-target store
                active? $ :active? target
                expanded? $ :expanded? target
              div
                {} (:class-name |ai-context-ignore)
                  :style $ {} (:position :fixed) (:right |16px) (:bottom |14px) (:z-index |1100) (:max-width |380px)
                if (not expanded?)
                  button $ {}
                    :class-name $ if active? (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                    :style $ {} (:height |32px) (:padding "|0 12px") (:border-radius |999px) (:box-shadow "|0 4px 14px rgba(24, 24, 27, 0.08)")
                    :inner-text $ if active?
                      str "|AI 定位: " (:card-id target)
                        if
                          >= (:slide-idx target) 0
                          str "| #" $ + (:slide-idx target) 1
                          , |
                      , "|AI 提示词定位（划词 / Option+点击）"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :toggle-ai-dock true
                  div
                    {} (:class-name |pane-fade-in)
                      :style $ {} (:width |372px) (:padding |14px) (:border-radius |10px) (:background-color |#ffffff) (:border "|1px solid #d4d4d8") (:box-shadow "|0 12px 32px rgba(24, 24, 27, 0.14)") (:display :flex) (:flex-direction :column) (:gap |10px)
                    div
                      {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                      span
                        {} $ :style $ {} (:font-size |12.5px) (:font-weight |650) (:color |#18181b)
                        <> "|界面位置 → AI 提示词桥接"
                      div
                        {} $ :style $ {} (:display :flex) (:gap |4px)
                        if active?
                          button $ {} (:class-name style/ghost-btn) (:inner-text "|清空")
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                -> Unit
                                :features :io :js-ffi :state
                              api/clear-focus-everywhere! d!
                          span $ {}
                        button $ {} (:class-name style/ghost-btn) (:inner-text "|收起")
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            d! $ app.types/Op :toggle-ai-dock false
                    if (not active?)
                      div
                        {} $ :style $ {} (:font-size |12px) (:color |#71717a) (:line-height |1.65)
                        <> "|在任意卡片正文中划选文字、Option+点击段落，或点「引用」，即可一键复制提示词或直接让 AI 执行 `./bin/crawler-shell focus` 读取。"
                      div
                        {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |8px)
                        div
                          {} $ :style $ {} (:padding "|8px 10px") (:border-radius |6px) (:background-color |#fafafa) (:border "|1px solid #e4e4e7") (:font-size |12px) (:display :flex) (:flex-direction :column) (:gap |4px)
                          div
                            {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |6px)
                            span
                              {} $ :style $ {} (:color |#18181b) (:font-weight |600) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                              <> $ str (:card-id target)
                                if
                                  >= (:slide-idx target) 0
                                  str "| · #" $ + (:slide-idx target) 1
                                  str "| · " $ :zone target
                            span
                              {} $ :style $ {} (:font-size |11px) (:color |#52525b)
                              <> "|focus 已同步"
                          if
                            not $ .blank? $ :selected-text target
                            div
                              {} $ :style $ {} (:color |#52525b) (:font-size |11.5px) (:line-height |1.5) (:max-height |60px) (:overflow-y :auto)
                              <> $ str "|“"
                                truncate-preview (:selected-text target) 150
                                , "|”"
                            span $ {}
                        input $ {} (:class-name style/light-input)
                          :value $ :user-note target
                          :placeholder "|可选：补充处理要求..."
                          :on-input $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            d! $ app.types/Op :edit-ai-note $ respo.core/event-value e
                        div
                          {} $ :style $ {} (:display :grid) (:grid-template-columns "|1.2fr 1fr 1fr 1fr") (:gap |5px)
                          button $ {} (:class-name style/primary-cta-btn) (:inner-text "|复制定位")
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                -> Unit
                                :features :io :js-ffi :state
                              api/target-and-copy! store target |locate true "|已复制到剪贴板" d!
                          button $ {} (:class-name style/pill-btn) (:inner-text "|联网深挖")
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                -> Unit
                                :features :io :js-ffi :state
                              api/target-and-copy! store target |news-expand true "|已复制联网深挖提示词" d!
                          button $ {} (:class-name style/pill-btn) (:inner-text "|深潜子卡")
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                -> Unit
                                :features :io :js-ffi :state
                              api/target-and-copy! store target |drill true "|已复制深潜提示词" d!
                          button $ {} (:class-name style/pill-btn) (:inner-text "|修订此处")
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                -> Unit
                                :features :io :js-ffi :state
                              api/target-and-copy! store target |refine true "|已复制修订提示词" d!
                        if
                          not $ .blank? $ :copied-tip target
                          div
                            {} $ :style $ {} (:font-size |11.5px) (:color |#52525b)
                            <> $ :copied-tip target
                          span $ {}
          :schema $ quote $ Fn app.types/Store (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-ai-selection-float $ %{} 'CodeEntry
          :code $ quote $ defn render-ai-selection-float (store)
            let
                target $ :ai-target store
              if
                not $ and (:active? target) (:float-open? target)
                span $ {}
                div
                  {} (:class-name "|ai-context-ignore pane-fade-in")
                    :style $ {} (:position :fixed)
                      :left $ str (:pos-x target) |px
                      :top $ str (:pos-y target) |px
                      :z-index |1200
                      :display :flex
                      :align-items :center
                      :gap |6px
                      :padding |6px
                      :border-radius |8px
                      :background-color |#ffffff
                      :border "|1px solid #d4d4d8"
                      :box-shadow "|0 8px 24px rgba(24, 24, 27, 0.12)"
                  button $ {} (:class-name style/primary-cta-btn)
                    :style $ {} (:height |26px) (:font-size |11.5px)
                    :inner-text "|复制选区定位"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                        -> Unit
                        :features :io :js-ffi :state
                      api/target-and-copy! store (assoc target :float-open? false) |locate true "|已复制选区定位（CLI focus 已同步）" d!
                  button $ {} (:class-name style/pill-btn)
                    :style $ {} (:height |26px) (:font-size |11.5px)
                    :inner-text "|联网深挖"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                        -> Unit
                        :features :io :js-ffi :state
                      api/target-and-copy! store (assoc target :float-open? false) |news-expand true "|已复制「联网深挖并挂载焦点子卡」提示词" d!
                  button $ {} (:class-name style/pill-btn)
                    :style $ {} (:height |26px) (:font-size |11.5px)
                    :inner-text "|深潜子卡"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                        -> Unit
                        :features :io :js-ffi :state
                      api/target-and-copy! store (assoc target :float-open? false) |drill true "|已复制「延伸子卡片」提示词" d!
                  button $ {} (:class-name style/pill-btn)
                    :style $ {} (:height |26px) (:font-size |11.5px)
                    :inner-text "|修订此处"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                        -> Unit
                        :features :io :js-ffi :state
                      api/target-and-copy! store (assoc target :float-open? false) |refine true "|已复制「原地修订此处」提示词" d!
                  button $ {} (:class-name style/ghost-btn)
                    :style $ {} $ :height |26px
                    :inner-text "|✕"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :hide-ai-float
          :schema $ quote $ Fn app.types/Store (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-card-drawer $ %{} 'CodeEntry
          :code $ quote $ defn render-card-drawer (selected-col form all-cards)
            let
                kind $ :kind form
                pid $ :parent-id form
                parent-label $ if (.blank? pid) "|当前话题顶层入口" $ match (find-card all-cards pid)
                  (:some pc)
                    str (:title pc) "| (" pid "|)"
                  (:none) pid
              div
                {} (:class-name |pane-fade-in)
                  :style $ {} (:margin "|12px 16px 0") (:padding |16px) (:border-radius |10px) (:background-color |#ffffff) (:border "|1px solid #d4d4d8") (:display :flex) (:flex-direction :column) (:gap |10px)
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |8px)
                    span
                      {} $ :style $ {} (:font-size |13px) (:font-weight |650) (:color |#18181b)
                      <> $ str "|新增卡片 · 挂载于: " parent-label
                    if
                      not $ .blank? pid
                      button $ {} (:class-name style/ghost-btn) (:inner-text "|改为顶层入口")
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :edit-card-form |parent-id |
                      span $ {}
                  div
                    {} $ :style $ {} (:display :flex) (:gap |4px)
                    button $ {}
                      :class-name $ if (= kind |note) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                      :inner-text "|正文 / 目录节点"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :edit-card-form |kind |note
                    button $ {}
                      :class-name $ if (= kind |frame) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                      :inner-text "|交互画布卡片"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :edit-card-form |kind |frame
                    button $ {}
                      :class-name $ if (= kind |link) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                      :inner-text "|文献链接"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :edit-card-form |kind |link
                div
                  {} $ :style $ {} (:display :grid) (:grid-template-columns "|2fr 1fr") (:gap |8px)
                  input $ {} (:class-name style/light-input)
                    :value $ :title form
                    :placeholder "|标题"
                    :on-input $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :edit-card-form |title $ respo.core/event-value e
                  input $ {} (:class-name style/light-input)
                    :value $ :tags form
                    :placeholder "|标签（逗号分隔）"
                    :on-input $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :edit-card-form |tags $ respo.core/event-value e
                input $ {} (:class-name style/light-input)
                  :value $ :question form
                  :placeholder "|导读摘要或核心问题（可选）"
                  :on-input $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn *dispatch-op $ -> Unit
                      -> Unit
                    d! $ app.types/Op :edit-card-form |question $ respo.core/event-value e
                textarea $ {} (:class-name style/light-input)
                  :style $ {} (:height |96px) (:padding "|8px 10px") (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace") (:resize :vertical)
                  :value $ :content form
                  :placeholder $ cond
                      = kind |frame
                      , "|输入自包含 HTML / Canvas 源码..."
                    (= kind |link) "|输入文献 URL..."
                    true "|输入 Markdown 正文（支持标题、表格与 LaTeX 数学公式）..."
                  :on-input $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn *dispatch-op $ -> Unit
                      -> Unit
                    d! $ app.types/Op :edit-card-form |content $ respo.core/event-value e
                if (= kind |frame)
                  textarea $ {} (:class-name style/light-input)
                    :style $ {} (:height |64px) (:padding "|8px 10px") (:resize :vertical)
                    :value $ :notes form
                    :placeholder "|伴随正文说明（支持 Markdown + 公式）..."
                    :on-input $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :edit-card-form |notes $ respo.core/event-value e
                  span $ {}
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :flex-end) (:gap |8px)
                  button $ {} (:class-name style/pill-btn) (:inner-text "|取消")
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :toggle-card-form false
                  button $ {} (:class-name style/primary-cta-btn) (:inner-text "|保存卡片")
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                        -> Unit
                        :features :io :js-ffi :state
                      api/submit-quick-card! selected-col form d!
          :schema $ quote $ Fn String app.types/NewCardForm (List app.types/CardItem) (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-card-media-and-notes $ %{} 'CodeEntry
          :code $ quote $ defn render-card-media-and-notes (store card nonce expanded?)
            let
                kind $ :kind card
                slide-idx $ .unwrap-or
                  get (:slide-indices store) (:id card)
                  , 0
                deck-mode $ .unwrap-or
                  get (:deck-modes store) (:id card)
                  , |compact
                frame-fold-key $ str |frame: $ :id card
                frame-open? $ or expanded? $ .unwrap-or
                  get (:expanded-media store) frame-fold-key
                  , false
                video-fold-key $ str |vidcard: $ :id card
                vidcard-open? $ or expanded? $ .unwrap-or
                  get (:expanded-media store) video-fold-key
                  , false
                body-notes $ cond
                    and
                      not $ .blank? $ :notes card
                      not $ .blank? $ :markdown card
                    str (:markdown card) "|\n\n" $ :notes card
                  (not (.blank? (:notes card)))
                    :notes card
                  true $ :markdown card
              div
                {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |16px)
                cond
                    = kind |deck
                    render-deck-stage store card slide-idx deck-mode expanded?
                  (= kind |frame)
                    let
                        src $ frame-src-with-nonce (:frame_url card) nonce expanded?
                        standalone-href $ str (:frame_url card) |?mode=standalone
                        h $ if expanded? 680 $ :height_px card
                      div
                        {} (:data-zone |frame) (:class-name style/media-fold-card)
                        div
                          {} (:class-name |ai-context-ignore)
                            :style $ {} (:display :grid) (:grid-template-columns "|minmax(0, 1fr) auto") (:align-items :center) (:gap |12px) (:padding "|10px 14px") (:background-color |#fafafa)
                          div
                            {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:min-width |0)
                            span
                              {} $ :style $ {} (:font-size |12.5px) (:font-weight |600) (:color |#18181b)
                              <> $ if frame-open? "|交互式实验画布（已展开）" "|交互式实验画布（已收起为卡片）"
                            span
                              {} $ :style $ {} (:font-size |12px) (:color |#71717a) (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                              <> $ if
                                .blank? $ :summary card
                                , "|按需展开画布实验，保持正文阅读稳定连贯" $ :summary card
                          div
                            {} $ :style $ {} (:display :flex) (:gap |6px) (:align-items :center)
                            if (not expanded?)
                              button $ {}
                                :class-name $ if frame-open? (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                                :inner-text $ if frame-open? "|收起画布" "|展开画布"
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :toggle-media-expanded frame-fold-key
                              span $ {}
                            if frame-open?
                              button $ {} (:class-name style/ghost-btn) (:inner-text "|重置")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :bump-frame-nonce $ :id card
                              span $ {}
                            if (not expanded?)
                              button $ {} (:class-name style/ghost-btn) (:inner-text "|弹窗")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :focus-card $ Some (:id card)
                              span $ {}
                            button $ {} (:class-name style/ghost-btn) (:inner-text "|引用")
                              :on-click $ fn (e d!)
                                fn-type $ Fn respo.schema/RespoEvent
                                  Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                  -> Unit
                                  :features :io :js-ffi :state
                                let
                                    t $ api/make-button-target (:id card) |frame -1 | -1 $ :summary card
                                  api/target-and-copy! store t |locate true "|已复制画布卡片定位（CLI focus 已同步）" d!
                            create-element :a
                              {} (:href standalone-href) (:target |_blank) (:rel |noreferrer)
                                :style $ {} (:color |#52525b) (:font-size |11.5px) (:text-decoration :none) (:padding "|0 4px")
                              <> "|新窗口 ↗"
                        if frame-open?
                          create-element :iframe $ {} (:src src) (:sandbox "|allow-scripts allow-same-origin") (:class-name |pane-fade-in)
                            :style $ {} (:width |100%)
                              :height $ str h |px
                              :border |0
                              :border-top "|1px solid #e4e4e7"
                              :background-color |#ffffff
                              :display :block
                          span $ {}
                  (= kind |image)
                    div
                      {} (:class-name style/media-fold-card)
                        :style $ {} $ :padding |10px
                      img $ {}
                        :src $ :media_url card
                        :alt $ :alt_text card
                        :style $ {} (:max-width |100%)
                          :max-height $ if expanded? |72vh |280px
                          :object-fit :contain
                          :border-radius |6px
                          :cursor :pointer
                          :display :block
                          :margin "|0 auto"
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :focus-card $ Some (:id card)
                      if
                        not $ .blank? $ :caption card
                        div
                          {} $ :style $ {} (:padding-top |8px) (:font-size |12px) (:color |#71717a) (:text-align :center)
                          <> $ :caption card
                        span $ {}
                  (= kind |video)
                    div
                      {} $ :class-name style/media-fold-card
                      div
                        {} (:class-name |ai-context-ignore)
                          :style $ {} (:height |40px) (:padding "|0 12px") (:display :flex) (:justify-content :space-between) (:align-items :center)
                        span
                          {} $ :style $ {} (:font-size |12.5px) (:font-weight |500) (:color |#27272a)
                          <> $ if
                            .blank? $ :caption card
                            , "|配套视频卡片" $ :caption card
                        if (not expanded?)
                          button $ {} (:class-name style/pill-btn)
                            :inner-text $ if vidcard-open? "|收起视频" "|展开视频"
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :toggle-media-expanded video-fold-key
                          span $ {}
                      if vidcard-open?
                        create-element :video $ {}
                          :src $ :media_url card
                          :poster $ :poster_url card
                          :controls true
                          :preload |metadata
                          :style $ {} (:width |100%) (:aspect-ratio "|16 / 9")
                            :max-height $ if expanded? |72vh |360px
                            :background-color |#f4f4f5
                            :display :block
                        span $ {}
                  (= kind |link)
                    div
                      {} (:class-name style/media-fold-card)
                        :style $ {} (:padding "|12px 14px") (:gap |6px)
                      create-element :a
                        {}
                          :href $ :link_url card
                          :target |_blank
                          :rel |noreferrer
                          :style $ {} (:color |#18181b) (:font-size |13.5px) (:font-weight |600) (:text-decoration :underline) (:text-decoration-color |#a1a1aa)
                        <> $ str (:domain card) "| · " (:link_url card) "| ↗"
                      if
                        not $ .blank? $ :excerpt card
                        render-md-block (:excerpt card) true
                        span $ {}
                  true $ span $ {}
                if
                  not $ .blank? body-notes
                  div
                    {} (:data-zone |notes)
                      :style $ {}
                        :padding-top $ if (= kind |note) |0px |16px
                        :border-top $ if (= kind |note) |none "|1px solid #e4e4e7"
                        :display :flex
                        :flex-direction :column
                        :gap |10px
                    if (= kind |deck)
                      div
                        {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                        span
                          {} $ :style $ {} (:font-size |13px) (:font-weight |600) (:color |#27272a)
                          <> "|配套讲义手册与参考资料"
                        button $ {}
                          :class-name $ str-spaced style/ghost-btn |ai-context-ignore
                          :inner-text "|引用讲义区"
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                              -> Unit
                              :features :io :js-ffi :state
                            let
                                snippet $ truncate-preview body-notes 260
                                t $ api/make-button-target (:id card) |notes -1 | -1 snippet
                              api/target-and-copy! store t |locate true "|已复制讲义区定位（CLI focus 已同步）" d!
                      span $ {}
                    render-md-block body-notes false
                  span $ {}
          :schema $ quote $ Fn app.types/Store app.types/CardItem Number Bool (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-col-drawer $ %{} 'CodeEntry
          :code $ quote $ defn render-col-drawer (form)
            div
              {} (:class-name |pane-fade-in)
                :style $ {} (:background-color |#ffffff) (:border "|1px solid #d4d4d8") (:border-radius |8px) (:padding |10px) (:display :flex) (:flex-direction :column) (:gap |8px)
              div
                {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center)
                span
                  {} $ :style $ {} (:font-size |12px) (:font-weight |600) (:color |#18181b)
                  <> "|新建分类 / 频道"
                div
                  {} $ :style $ {} (:display :flex) (:gap |4px)
                  button $ {}
                    :class-name $ if
                      not= (:kind form) |news
                      str-spaced style/ghost-btn style/pill-btn-selected
                      , style/ghost-btn
                    :inner-text "|知识专题"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :edit-col-form |kind |topic
                  button $ {}
                    :class-name $ if
                      = (:kind form) |news
                      str-spaced style/ghost-btn style/pill-btn-selected
                      , style/ghost-btn
                    :inner-text "|新闻频道"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :edit-col-form |kind |news
              input $ {} (:class-name style/light-input)
                :value $ :title form
                :placeholder "|话题名称"
                :on-input $ fn (e d!)
                  fn-type $ Fn respo.schema/RespoEvent
                    Fn *dispatch-op $ -> Unit
                    -> Unit
                  d! $ app.types/Op :edit-col-form |title $ respo.core/event-value e
              input $ {} (:class-name style/light-input)
                :value $ :topic form
                :placeholder "|领域分组（如：mathematics）"
                :on-input $ fn (e d!)
                  fn-type $ Fn respo.schema/RespoEvent
                    Fn *dispatch-op $ -> Unit
                    -> Unit
                  d! $ app.types/Op :edit-col-form |topic $ respo.core/event-value e
              textarea $ {} (:class-name style/light-input)
                :value $ :summary form
                :placeholder "|一句话说明主线..."
                :style $ {} (:height |52px) (:padding "|6px 10px") (:resize :vertical)
                :on-input $ fn (e d!)
                  fn-type $ Fn respo.schema/RespoEvent
                    Fn *dispatch-op $ -> Unit
                    -> Unit
                  d! $ app.types/Op :edit-col-form |summary $ respo.core/event-value e
              div
                {} $ :style $ {} (:display :flex) (:gap |6px) (:justify-content :flex-end)
                button $ {} (:class-name style/pill-btn) (:inner-text "|取消")
                  :on-click $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn *dispatch-op $ -> Unit
                      -> Unit
                    d! $ app.types/Op :toggle-col-form false
                button $ {} (:class-name style/primary-cta-btn) (:inner-text "|创建话题")
                  :on-click $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                      -> Unit
                      :features :io :js-ffi :state
                    api/submit-collection! form d!
          :schema $ quote $ Fn app.types/NewCollectionForm (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-deck-compact-prose $ %{} 'CodeEntry
          :code $ quote $ defn render-deck-compact-prose
            store card slides total has-video? video-dom-id video-fold-key sec-prefix show-thumbs?
            let
                toc-key $ str |toc: $ :id card
                toc-open? $ .unwrap-or
                  get (:expanded-media store) toc-key
                  , false
                chapter-idxs $ foldl (range total) ([])
                  fn (acc idx)
                    fn-type $ Fn (List Number) Number $ -> (List Number)
                    match (nth slides idx)
                      (:none) acc
                      (:some s)
                        if (is-chapter-head-slide? idx s) (conj acc idx) acc
              div
                {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |16px)
                div
                  {} $ :class-name style/media-fold-card
                  div
                    {}
                      :style $ {} (:height |36px) (:padding "|0 12px") (:display :flex) (:justify-content :space-between) (:align-items :center) (:cursor :pointer)
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-media-expanded toc-key
                    span
                      {} $ :style $ {} (:font-size |12.5px) (:font-weight |500) (:color |#3f3f46)
                      <> $ str "|章节目录 · 共 " (count chapter-idxs) "| 幕 / " total "| 小节"
                    span
                      {} $ :style $ {} (:font-size |11.5px) (:color |#71717a)
                      <> $ if toc-open? "|收起" "|展开"
                  if toc-open?
                    create-element-list :div
                      {} $ :style $ {} (:padding "|10px 12px") (:border-top "|1px solid #e4e4e7") (:background-color |#ffffff) (:display :grid) (:grid-template-columns "|repeat(2, minmax(0, 1fr))") (:gap |6px)
                      map chapter-idxs $ fn (idx)
                        fn-type $ Fn Number $ -> (JsNullish respo.schema/ChildNode)
                        let
                            s $ .unwrap-or-else (nth slides idx)
                              fn ()
                                fn-type $ Fn $ -> app.types/SlideItem
                                raise |missing-chapter-slide
                          button $ {} (:class-name style/ghost-btn)
                            :style $ {} (:justify-content :flex-start) (:overflow :hidden) (:text-overflow :ellipsis)
                            :inner-text $ if (:has_start_sec s)
                              str
                                format-mm-ss $ :start_sec s
                                , "| · " $ short-chapter-label $ :title s
                              short-chapter-label $ :title s
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :set-slide-index (:id card) idx
                              api/scroll-element-into-view! $ str sec-prefix idx
                    span $ {}
                create-element-list :div
                  {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |16px)
                  map-indexed slides $ fn (idx s)
                    fn-type $ Fn Number app.types/SlideItem $ -> (JsNullish respo.schema/ChildNode)
                    let
                        is-head? $ is-chapter-head-slide? idx s
                        s-sec $ if (:has_start_sec s) (:start_sec s) -1
                        fig-key $ str |fig: (:id card) |: idx
                        fig-zoomed? $ .unwrap-or
                          get (:expanded-media store) fig-key
                          , false
                        has-img? $ and show-thumbs? $ not
                          .blank? $ :image_url s
                        use-rail? $ and has-img? $ not fig-zoomed?
                      div
                        {}
                          :id $ str sec-prefix idx
                          :data-zone |slide
                          :data-sidx $ str idx
                          :data-stitle $ :title s
                          :data-ssec $ str s-sec
                          :style $ {} (:display :flex) (:flex-direction :column) (:gap |10px)
                            :padding-top $ if
                              and is-head? $ > idx 0
                              , |16px |0px
                            :border-top $ if
                              and is-head? $ > idx 0
                              , "|1px solid #e4e4e7" |none
                        if is-head?
                          div
                            {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :baseline) (:gap |8px)
                            div
                              {} $ :style $ {} (:font-size |16.5px) (:font-weight |650) (:color |#18181b) (:line-height |1.4)
                              <> $ short-chapter-label $ :title s
                            span
                              {} $ :style $ {} (:font-size |11.5px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                              <> $ if (:has_start_sec s)
                                format-mm-ss $ :start_sec s
                                , |
                          span $ {}
                        if (and has-img? fig-zoomed?)
                          div
                            {} (:class-name style/media-fold-card)
                              :style $ {} $ :padding |8px
                            div
                              {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:margin-bottom |6px) (:padding "|0 4px")
                              span
                                {} $ :style $ {} (:font-size |11.5px) (:color |#71717a)
                                <> $ str "|插图 #" (+ idx 1) "| · " $ :subtitle s
                              button $ {} (:class-name style/ghost-btn) (:inner-text "|收为缩略图")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :toggle-media-expanded fig-key
                            img $ {}
                              :src $ :image_url s
                              :alt $ :title s
                              :class-name |thumb-16x9
                              :style $ {} (:max-height |380px) (:object-fit :contain) (:border "|1px solid #e4e4e7") (:background-color |#ffffff) (:cursor :pointer)
                              :on-click $ fn (e d!)
                                fn-type $ Fn respo.schema/RespoEvent
                                  Fn *dispatch-op $ -> Unit
                                  -> Unit
                                d! $ app.types/Op :toggle-media-expanded fig-key
                          span $ {}
                        div
                          {}
                            :class-name $ if use-rail? |prose-rail-grid |
                            :style $ if use-rail? ({})
                              {} (:display :flex) (:flex-direction :column)
                          div
                            {} $ :style $ {} (:min-width |0) (:display :flex) (:flex-direction :column) (:gap |6px)
                            if
                              not $ empty? $ :bullets s
                              create-element-list :div
                                {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |4px)
                                map (:bullets s)
                                  fn (b)
                                    fn-type $ Fn String $ -> (JsNullish respo.schema/ChildNode)
                                    div
                                      {} $ :style $ {} (:display :flex) (:align-items :flex-start) (:gap |8px)
                                      span
                                        {} $ :style $ {} (:color |#71717a)
                                        <> "|•"
                                      render-md-block b true
                              span $ {}
                            if
                              not $ .blank? $ :callout s
                              div
                                {} $ :style $ {} (:padding "|10px 12px") (:border-radius |6px) (:background-color |#fafafa) (:border "|1px solid #e4e4e7") (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace") (:font-size |12.8px) (:color |#18181b) (:white-space :pre-wrap)
                                <> $ :callout s
                              span $ {}
                            if
                              not $ .blank? $ :narration s
                              render-md-block (:narration s) false
                              span $ {}
                            div
                              {} (:class-name |ai-context-ignore)
                                :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:margin-top |2px)
                              span
                                {} $ :style $ {} (:font-size |11px) (:color |#a1a1aa) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                <> $ str |#
                                  pad-order-num $ + idx 1
                                  if
                                    .blank? $ :subtitle s
                                    , | $ str "| · " $ :subtitle s
                              if
                                and has-video? $ :has_start_sec s
                                button $ {} (:class-name style/ghost-btn)
                                  :style $ {} (:height |22px) (:padding "|0 7px") (:font-size |11px)
                                  :inner-text $ str "|播放 " $ format-mm-ss (:start_sec s)
                                  :on-click $ fn (e d!)
                                    fn-type $ Fn respo.schema/RespoEvent
                                      Fn *dispatch-op $ -> Unit
                                      -> Unit
                                    d! $ app.types/Op :set-media-expanded video-fold-key true
                                    d! $ app.types/Op :set-slide-index (:id card) idx
                                    api/seek-and-scroll-video! video-dom-id (:start_sec s) true true
                                span $ {}
                              button $ {} (:class-name style/ghost-btn)
                                :style $ {} (:height |22px) (:padding "|0 7px") (:font-size |11px)
                                :inner-text "|引用此段"
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                    -> Unit
                                    :features :io :js-ffi :state
                                  let
                                      snippet $ truncate-preview (:narration s) 260
                                      t $ api/make-button-target (:id card) |slide idx (:title s) s-sec snippet
                                    api/target-and-copy! store t |locate true "|已复制本段定位（CLI focus 已同步）" d!
                          if use-rail?
                            div
                              {} (:class-name |ai-context-ignore)
                                :style $ {} (:width |152px) (:background-color |#fafafa) (:border "|1px solid #e4e4e7") (:border-radius |6px) (:padding |4px) (:cursor :pointer) (:display :flex) (:flex-direction :column) (:gap |4px)
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :toggle-media-expanded fig-key
                              img $ {}
                                :src $ :image_url s
                                :alt $ :title s
                                :loading |lazy
                                :class-name |thumb-16x9
                              span
                                {} $ :style $ {} (:font-size |10.5px) (:color |#71717a) (:text-align :center)
                                <> "|点击放大插图"
                            span $ {}
          :schema $ quote $ Fn app.types/Store app.types/CardItem (List app.types/SlideItem) Number Bool String String String Bool (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-deck-stage $ %{} 'CodeEntry
          :code $ quote $ defn render-deck-stage (store card slide-idx deck-mode expanded?)
            let
                slides $ :slides card
                total $ count slides
                safe-idx $ if (<= total 0) 0 $ if (>= slide-idx total) (- total 1)
                  if (< slide-idx 0) 0 slide-idx
                has-video? $ not $ .blank? (:media_url card)
                eff-mode $ if (.blank? deck-mode) |compact deck-mode
                video-fold-key $ str |video: $ :id card
                video-open? $ .unwrap-or
                  get (:expanded-media store) video-fold-key
                  , false
                video-dom-id $ str |deck-video- (:id card) (if expanded? |-full |-inline)
                sec-prefix $ str |deck-sec- (:id card) (if expanded? |-full- |-inline-)
              if (<= total 0)
                div
                  {} $ :style $ {} (:padding |12px) (:color |#71717a)
                  <> "|此讲义暂无分镜段落。"
                let
                    cur-slide $ .unwrap-or-else (nth slides safe-idx)
                      fn ()
                        fn-type $ Fn $ -> app.types/SlideItem
                        raise |missing-deck-slide
                    cur-sec $ if (:has_start_sec cur-slide) (:start_sec cur-slide) -1
                  div
                    {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |14px)
                    div
                      {} (:class-name |ai-context-ignore)
                        :style $ {} (:height |40px) (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px) (:padding "|0 10px") (:border-radius |8px) (:background-color |#fafafa) (:border "|1px solid #e4e4e7")
                      div
                        {} $ :style $ {} (:display :flex) (:gap |4px) (:align-items :center)
                        button $ {}
                          :class-name $ if (= eff-mode |compact) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                          :style $ {} (:height |26px) (:font-size |11.5px)
                          :inner-text "|精读伴图"
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            d! $ app.types/Op :set-deck-mode (:id card) |compact
                        button $ {}
                          :class-name $ if (= eff-mode |text) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                          :style $ {} (:height |26px) (:font-size |11.5px)
                          :inner-text "|纯文字"
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            d! $ app.types/Op :set-deck-mode (:id card) |text
                        button $ {}
                          :class-name $ if (= eff-mode |slides) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                          :style $ {} (:height |26px) (:font-size |11.5px)
                          :inner-text "|逐页翻页"
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            d! $ app.types/Op :set-deck-mode (:id card) |slides
                      if has-video?
                        button $ {}
                          :class-name $ if video-open? (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                          :style $ {} (:height |26px) (:font-size |11.5px)
                          :inner-text $ if video-open? "|收起视频" "|展开配套视频"
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            d! $ app.types/Op :toggle-media-expanded video-fold-key
                        span $ {}
                    if (and has-video? video-open?)
                      div
                        {}
                          :class-name $ str-spaced style/media-fold-card |pane-fade-in
                          :style $ {} $ :padding |8px
                        create-element :video $ {} (:id video-dom-id)
                          :src $ :media_url card
                          :poster $ :poster_url card
                          :controls true
                          :preload |metadata
                          :style $ {} (:width |100%) (:aspect-ratio "|16 / 9")
                            :max-height $ if expanded? |54vh |330px
                            :background-color |#f4f4f5
                            :border-radius |6px
                            :display :block
                      span $ {}
                    list->
                      {} $ :style $ {} (:display :flex) (:flex-direction :column)
                      [] $ cond
                          = eff-mode |compact
                          [] |mode:compact $ render-deck-compact-prose store card slides total has-video? video-dom-id video-fold-key sec-prefix true
                        (= eff-mode |text)
                          [] |mode:text $ render-deck-compact-prose store card slides total has-video? video-dom-id video-fold-key sec-prefix false
                        true $ [] |mode:slides $ div
                          {} (:data-zone |slide)
                            :data-sidx $ str safe-idx
                            :data-stitle $ :title cur-slide
                            :data-ssec $ str cur-sec
                            :class-name style/media-fold-card
                            :style $ {} (:padding |16px) (:background-color |#ffffff) (:gap |14px)
                          div
                            {} (:class-name |ai-context-ignore)
                              :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                            div
                              {} $ :style $ {} (:display :flex) (:gap |6px) (:align-items :center)
                              button $ {} (:class-name style/pill-btn) (:inner-text "|上一页")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  let
                                      prev-i $ if (<= safe-idx 0) (- total 1) (- safe-idx 1)
                                    d! $ app.types/Op :set-slide-index (:id card) prev-i
                              span
                                {} $ :style $ {} (:font-size |12px) (:color |#52525b) (:min-width |54px) (:text-align :center) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                <> $ str (+ safe-idx 1) "| / " total
                              button $ {} (:class-name style/pill-btn) (:inner-text "|下一页")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  let
                                      next-i $ if
                                        >= (+ safe-idx 1) total
                                        , 0 $ + safe-idx 1
                                    d! $ app.types/Op :set-slide-index (:id card) next-i
                            div
                              {} $ :style $ {} (:display :flex) (:gap |6px)
                              button $ {} (:class-name style/ghost-btn) (:inner-text "|引用本页")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                                    -> Unit
                                    :features :io :js-ffi :state
                                  let
                                      snippet $ truncate-preview (:narration cur-slide) 260
                                      t $ api/make-button-target (:id card) |slide safe-idx (:title cur-slide) cur-sec snippet
                                    api/target-and-copy! store t |locate true "|已复制本页定位（CLI focus 已同步）" d!
                              if
                                and has-video? $ :has_start_sec cur-slide
                                button $ {} (:class-name style/ghost-btn)
                                  :inner-text $ str "|播放 " $ format-mm-ss (:start_sec cur-slide)
                                  :on-click $ fn (e d!)
                                    fn-type $ Fn respo.schema/RespoEvent
                                      Fn *dispatch-op $ -> Unit
                                      -> Unit
                                    d! $ app.types/Op :set-media-expanded video-fold-key true
                                    api/seek-and-scroll-video! video-dom-id (:start_sec cur-slide) true false
                                span $ {}
                          div
                            {} $ :style $ {} (:font-size |17px) (:font-weight |650) (:color |#18181b)
                            <> $ :title cur-slide
                          if
                            not $ .blank? $ :image_url cur-slide
                            img $ {}
                              :src $ :image_url cur-slide
                              :alt $ :title cur-slide
                              :class-name |thumb-16x9
                              :style $ {} (:max-height |340px) (:object-fit :contain) (:border "|1px solid #e4e4e7") (:background-color |#fafafa)
                            span $ {}
                          if
                            not $ .blank? $ :narration cur-slide
                            render-md-block (:narration cur-slide) false
                            span $ {}
          :schema $ quote $ Fn app.types/Store app.types/CardItem Number String Bool (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-directory-item-row $ %{} 'CodeEntry
          :code $ quote $ defn render-directory-item-row (child idx-num open-depth active-in-next? provenance-label)
            let
                has-sub? $ > (:child_count child) 0
              div
                {}
                  :data-cid $ :id child
                  :class-name $ if active-in-next? (str-spaced style/dir-row style/dir-row-active) style/dir-row
                  :on-click $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn *dispatch-op $ -> Unit
                      -> Unit
                    d! $ app.types/Op :open-at-depth open-depth $ :id child
                    api/scroll-pane-into-view! $ str |pane-col- $ :id child
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |6px)
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:min-width |0) (:overflow :hidden)
                    span
                      {} $ :style $ {} (:font-size |11px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                      <> $ pad-order-num idx-num
                    span
                      {} $ :class-name style/gray-badge
                      <> $ if
                        = (:kind child) |deck
                        str "|图文 "
                          count $ :slides child
                          , "| 节"
                        kind-label $ :kind child
                    if
                      not $ .blank? provenance-label
                      span
                        {} (:class-name style/gray-badge)
                          :style $ {} (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis) (:max-width |150px)
                        <> provenance-label
                      span $ {}
                    if has-sub?
                      span
                        {} $ :class-name style/gray-badge
                        <> $ str "|子目录 " $ :child_count child
                      span $ {}
                  span
                    {} $ :style $ {} (:font-size |11px)
                      :color $ if active-in-next? |#18181b |#a1a1aa
                      :flex-shrink |0
                    <> $ if active-in-next? "|已打开 →" "|→"
                div
                  {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:min-width |0)
                  div
                    {} (:class-name |line-clamp-2)
                      :style $ {} (:font-size |13.2px) (:font-weight |600) (:color |#18181b) (:line-height |1.4)
                    <> $ :title child
                  let
                      preview $ truncate-preview (card-preview-text child) 76
                    if
                      not $ .blank? preview
                      div
                        {} $ :style $ {} (:font-size |12px) (:color |#71717a) (:line-height |1.45) (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                        <> preview
                      span $ {}
          :schema $ quote $ Fn app.types/CardItem Number Number Bool String (-> respo.schema/Element) (:features :js-ffi)
        'render-focus-modal $ %{} 'CodeEntry
          :code $ quote $ defn render-focus-modal (store card nonce)
            div
              {} (:class-name style/modal-backdrop)
                :on-click $ fn (e d!)
                  fn-type $ Fn respo.schema/RespoEvent
                    Fn *dispatch-op $ -> Unit
                    -> Unit
                  d! $ app.types/Op :focus-card None
              div
                {}
                  :data-cid $ :id card
                  :class-name style/modal-panel
                  :on-click $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn *dispatch-op $ -> Unit
                      -> Unit
                    , &unit
                div
                  {} $ :style $ {} (:height |48px) (:padding "|0 20px") (:border-bottom "|1px solid #e4e4e7") (:background-color |#fafafa) (:display :flex) (:justify-content :space-between) (:align-items :center)
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |10px) (:min-width |0)
                    span
                      {} $ :class-name style/gray-badge
                      <> $ kind-label $ :kind card
                    span
                      {} $ :style $ {} (:font-size |15.5px) (:font-weight |650) (:color |#18181b) (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                      <> $ :title card
                  button $ {} (:class-name style/pill-btn) (:inner-text "|关闭")
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :focus-card None
                div
                  {} (:class-name |stable-scroll)
                    :style $ {} (:overflow-y :auto) (:padding "|20px 28px 36px")
                  render-card-media-and-notes store card nonce true
          :schema $ quote $ Fn app.types/Store app.types/CardItem Number (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-inline-subdirectory $ %{} 'CodeEntry
          :code $ quote $ defn render-inline-subdirectory (store card children open-depth next-open-opt)
            let
                fold-key $ str |subdir: $ :id card
                collapsed? $ .unwrap-or
                  get (:expanded-media store) fold-key
                  , false
                two-col? $ >= (count children) 4
              div
                {} $ :class-name style/subdir-box
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                  div
                    {}
                      :style $ {} (:display :flex) (:align-items :center) (:gap |8px) (:cursor :pointer)
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-media-expanded fold-key
                    span
                      {} $ :style $ {} (:font-size |12.5px) (:font-weight |600) (:color |#18181b)
                      <> $ str "|本节下属目录 (" (count children) "|)"
                    span
                      {} $ :style $ {} (:font-size |11.5px) (:color |#71717a)
                      <> $ if collapsed? "|展开" "|收起"
                  button $ {}
                    :class-name $ str-spaced style/ghost-btn |ai-context-ignore
                    :inner-text "|+ 新增子项"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :open-child-card-form $ :id card
                if collapsed?
                  span $ {}
                  list->
                    {} $ :class-name $ if two-col? |subdir-grid-2col |subdir-grid-1col
                    map-indexed children $ fn (c-idx ch)
                      fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                      let
                          is-next? $ match next-open-opt
                            (:some nid)
                              = nid $ :id ch
                            (:none) false
                        [] (:id ch)
                          render-directory-item-row ch (+ c-idx 1) open-depth is-next? |
          :schema $ quote $ Fn app.types/Store app.types/CardItem (List app.types/CardItem) Number (Option String) (-> respo.schema/Element) (:features :js-ffi)
        'render-md-block $ %{} 'CodeEntry
          :code $ quote $ defn render-md-block (raw compact?)
            div $ {}
              :class-name $ if compact? "|md-prose md-prose-compact" |md-prose
              :innerHTML $ api/md->html raw
          :schema $ quote $ Fn String Bool (-> respo.schema/Element) (:features :js-ffi)
        'render-news-feed-stage $ %{} 'CodeEntry
          :code $ quote $ defn render-news-feed-stage (store active-col-opt)
            let
                all-cols $ :collections store
                news-cols $ filter all-cols $ fn (c)
                  fn-type $ Fn app.types/CollectionItem $ -> Bool
                  = (:kind c) |news
                news-col-set $ foldl news-cols (#{})
                  fn (acc nc)
                    fn-type $ Fn (Set String) app.types/CollectionItem $ -> (Set String)
                    include acc $ :id nc
                col-title-map $ foldl news-cols ({})
                  fn (acc nc)
                    fn-type $ Fn (Map String String) app.types/CollectionItem $ -> (Map String String)
                    assoc acc (:id nc) (:title nc)
                selected-col $ :selected-collection store
                selected-date $ :selected-news-date store
                q $ .trim $ :search-query store
                all-cards $ :cards store
                channel-cards $ filter all-cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  if (= selected-col |news-hub)
                    includes? news-col-set $ :collection_id c
                    = (:collection_id c) selected-col
                digest-roots $ filter channel-cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  .blank? $ :parent_id c
                effective-items $ all-news-items-in-scope all-cols all-cards selected-col
                all-dates $ unique-sorted-dates effective-items
                date-counts $ count-news-by-date effective-items
                searching? $ not $ .blank? q
                effective-date $ resolve-effective-news-date selected-date all-dates searching?
                filtered-items $ filter effective-items $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  let
                      date-ok? $ or (= effective-date |all)
                        = (:date_key c) effective-date
                    if (not date-ok?) false $ if (not searching?) true $ or (card-matches? c selected-col |all q)
                      any?
                        children-of all-cards $ :id c
                        fn (kid)
                          fn-type $ Fn app.types/CardItem $ -> Bool
                          card-matches? kid selected-col |all q
                hot-tags $ top-news-tags filtered-items 8
                show-all-key $ str |news-show-all: selected-col |: effective-date
                show-all? $ .unwrap-or
                  get (:expanded-media store) show-all-key
                  , false
                total-filtered $ count filtered-items
                cap-needed? $ and (= effective-date |all) (> total-filtered 40) (not show-all?)
                rendered-items $ if cap-needed?
                  slice filtered-items 0 $ Some 40
                  , filtered-items
                hidden-count $ - total-filtered $ count rendered-items
                visible-dates $ unique-sorted-dates rendered-items
                recent-dates $ slice all-dates 0 $ Some
                  if
                    > (count all-dates) 10
                    , 10 $ count all-dates
                knowledge-matches $ if (not searching?) ([])
                  let
                      raw-k $ filter all-cards $ fn (c)
                        fn-type $ Fn app.types/CardItem $ -> Bool
                        and
                          not $ includes? news-col-set $ :collection_id c
                          card-matches? c |all |all q
                    slice raw-k 0 $ Some $ if
                      > (count raw-k) 8
                      , 8 (count raw-k)
              div
                {} $ :class-name $ str-spaced style/overview-scroll "|stable-scroll pane-fade-in"
                div
                  {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto 16px") (:display :flex) (:flex-direction :column) (:gap |12px)
                  div
                    {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :baseline) (:gap |12px) (:flex-wrap :wrap)
                    div
                      {} $ :style $ {} (:display :flex) (:align-items :baseline) (:gap |10px) (:flex-wrap :wrap)
                      span
                        {} $ :style $ {} (:font-size |17px) (:font-weight |650) (:color |#18181b)
                        <> $ match active-col-opt
                          (:some col) (:title col)
                          (:none)
                            if (= effective-date |all) "|每日简报总览" $ str "|📅 " effective-date "| 每日简报合集"
                      span
                        {} $ :style $ {} (:font-size |12.5px) (:color |#71717a)
                        <> $ match active-col-opt
                          (:some col) (:summary col)
                          (:none) "|按日期汇总当日全部频道简讯，点击任意条目后左侧保持当日列表，方便逐条顺读"
                    span
                      {} $ :style $ {} (:font-size |12px) (:color |#71717a) (:white-space :nowrap)
                      <> $ str (count news-cols) "| 个频道 · "
                        if (= effective-date |all) "|全部日期" effective-date
                        , "| · 当日 " total-filtered "| 条（历史共 " (count effective-items) "| 条）"
                  if
                    > (count all-dates) 0
                    div
                      {} $ :style $ {} (:display :flex) (:flex-wrap :wrap) (:gap |6px) (:align-items :center)
                      span
                        {} $ :style $ {} (:font-size |11.5px) (:color |#71717a) (:margin-right |2px)
                        <> "|按日期:"
                      list->
                        {} $ :style $ {} (:display :contents)
                        map recent-dates $ fn (dk)
                          fn-type $ Fn String $ -> (Tuple String respo.schema/Element)
                          let
                              cnt $ .unwrap-or (get date-counts dk) 0
                            [] (str |dt: dk)
                              button $ {}
                                :class-name $ if (= effective-date dk) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                                :inner-text $ str dk "| (" cnt "|)"
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :select-news-date dk
                      button $ {}
                        :class-name $ if (= effective-date |all) (str-spaced style/ghost-btn style/pill-btn-selected) style/ghost-btn
                        :inner-text "|全部日期"
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :select-news-date |all
                    span $ {}
                  div
                    {} $ :style $ {} (:display :flex) (:flex-wrap :wrap) (:gap |6px) (:align-items :center)
                    span
                      {} $ :style $ {} (:font-size |11.5px) (:color |#71717a) (:margin-right |2px)
                      <> "|按频道:"
                    button $ {}
                      :class-name $ if (= selected-col |news-hub) (str-spaced style/ghost-btn style/pill-btn-selected) style/ghost-btn
                      :inner-text $ str "|全部频道 (" (count news-cols) "|)"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :select-collection |news-hub
                    list->
                      {} $ :style $ {} (:display :contents)
                      map news-cols $ fn (nc)
                        fn-type $ Fn app.types/CollectionItem $ -> (Tuple String respo.schema/Element)
                        []
                          str |ch: $ :id nc
                          button $ {}
                            :class-name $ if
                              = selected-col $ :id nc
                              str-spaced style/ghost-btn style/pill-btn-selected
                              , style/ghost-btn
                            :inner-text $ :title nc
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :select-collection $ :id nc
                  if
                    > (count hot-tags) 0
                    div
                      {} $ :style $ {} (:display :flex) (:flex-wrap :wrap) (:gap |6px) (:align-items :center)
                      span
                        {} $ :style $ {} (:font-size |11.5px) (:color |#71717a) (:margin-right |2px)
                        <> "|热门标签:"
                      render-tag-list hot-tags $ :search-query store
                    span $ {}
                if (empty? news-cols)
                  div
                    {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto") (:padding |32px) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:text-align :center) (:color |#71717a) (:font-size |13px)
                    <> "|尚未注册新闻频道。可通过 `./bin/crawler-shell news channel register` 注册分类后按日期投递每日简讯。"
                  if (empty? rendered-items)
                    div
                      {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto") (:padding |32px) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:text-align :center) (:color |#71717a) (:font-size |13px)
                      <> "|当前筛选条件下暂无新闻条目。"
                    if (empty? visible-dates)
                      list->
                        {} (:class-name |subdir-grid-2col)
                          :style $ {} (:max-width |1440px) (:margin "|0 auto")
                        map rendered-items $ fn (item)
                          fn-type $ Fn app.types/CardItem $ -> (Tuple String respo.schema/Element)
                          let
                              ct $ .unwrap-or
                                get col-title-map $ :collection_id item
                                :collection_id item
                            [] (:id item) (render-news-item-card store item ct)
                      list->
                        {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto") (:display :flex) (:flex-direction :column) (:gap |20px)
                        map visible-dates $ fn (dk)
                          fn-type $ Fn String $ -> (Tuple String respo.schema/Element)
                          let
                              day-items $ filter rendered-items $ fn (c)
                                fn-type $ Fn app.types/CardItem $ -> Bool
                                = (:date_key c) dk
                              day-digests $ filter digest-roots $ fn (dr)
                                fn-type $ Fn app.types/CardItem $ -> Bool
                                = (:date_key dr) dk
                              digest-note $ match (first day-digests)
                                (:some d) (:question d)
                                (:none) |
                            [] dk $ div
                              {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |10px)
                              div
                                {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :baseline) (:gap |10px) (:padding-bottom |6px) (:border-bottom "|1px solid #e4e4e7")
                                div
                                  {} $ :style $ {} (:display :flex) (:align-items :baseline) (:gap |10px) (:flex-wrap :wrap)
                                  span
                                    {} $ :style $ {} (:font-size |15px) (:font-weight |650) (:color |#18181b) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                    <> dk
                                  span
                                    {} $ :class-name style/gray-badge
                                    <> $ str (count day-items) "| 条简讯"
                                  if
                                    and (not= selected-col |news-hub)
                                      not $ .blank? digest-note
                                    span
                                      {} $ :style $ {} (:font-size |12.5px) (:color |#71717a)
                                      <> digest-note
                                    span $ {}
                              list->
                                {} $ :class-name $ if
                                  >= (count day-items) 2
                                  , |subdir-grid-2col |subdir-grid-1col
                                map day-items $ fn (item)
                                  fn-type $ Fn app.types/CardItem $ -> (Tuple String respo.schema/Element)
                                  let
                                      ct $ .unwrap-or
                                        get col-title-map $ :collection_id item
                                        :collection_id item
                                    [] (:id item) (render-news-item-card store item ct)
                if (> hidden-count 0)
                  div
                    {} $ :style $ {} (:max-width |1440px) (:margin "|18px auto 0") (:display :flex) (:justify-content :center)
                    button $ {} (:class-name style/pill-btn)
                      :style $ {} (:height |34px) (:padding "|0 18px") (:font-size |12.5px)
                      :inner-text $ str "|展开剩余 " hidden-count "| 条简讯（共 " total-filtered "| 条）"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-media-expanded show-all-key
                  span $ {}
                if
                  not $ empty? knowledge-matches
                  div
                    {} $ :style $ {} (:max-width |1440px) (:margin "|24px auto 0") (:display :flex) (:flex-direction :column) (:gap |10px)
                    div
                      {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding-bottom |6px) (:border-bottom "|1px solid #e4e4e7")
                      span
                        {} $ :style $ {} (:font-size |14px) (:font-weight |650) (:color |#18181b)
                        <> $ str "|📚 知识库关联专题与讲义章节 (" (count knowledge-matches) "|)"
                      span
                        {} $ :style $ {} (:font-size |12px) (:color |#71717a)
                        <> $ str "|与 “" q "|” 共鸣的长期知识节点，点击可直达深读"
                    list->
                      {} $ :class-name |subdir-grid-2col
                      map-indexed knowledge-matches $ fn (k-idx kcard)
                        fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                        let
                            prov $ card-provenance-badge all-cols selected-col kcard
                          [] (:id kcard)
                            render-directory-item-row kcard (+ k-idx 1) 0 false prov
                  span $ {}
          :schema $ quote $ Fn app.types/Store (Option app.types/CollectionItem) (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-news-item-card $ %{} 'CodeEntry
          :code $ quote $ defn render-news-item-card (store item col-title)
            let
                takeaway $ card-preview-text item
                focal-count $ :child_count item
                rel-count $ count $ :related_ids item
                raw-tags $ filter (:tags item)
                  fn (t)
                    fn-type $ Fn String $ -> Bool
                    not $ is-generic-tag? t
                visible-tags $ slice raw-tags 0 $ Some
                  if
                    > (count raw-tags) 3
                    , 3 $ count raw-tags
                has-footer? $ or (> focal-count 0) (> rel-count 0)
                  not $ empty? visible-tags
              div
                {}
                  :data-cid $ :id item
                  :data-norigin $ :id item
                  :style $ {} (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:padding "|14px 16px") (:display :flex) (:flex-direction :column) (:gap |8px)
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px) (:flex-wrap :wrap)
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:flex-wrap :wrap)
                    span
                      {} $ :class-name style/gray-badge
                      <> col-title
                    if
                      not $ .blank? $ :date_key item
                      span
                        {} $ :style $ {} (:font-size |11.5px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                        <> $ :date_key item
                      span $ {}
                    if
                      not $ .blank? $ :source_url item
                      create-element :a
                        {}
                          :href $ :source_url item
                          :target |_blank
                          :rel "|noopener noreferrer"
                          :class-name style/ghost-btn
                          :style $ {} (:height |21px) (:padding "|0 7px") (:font-size |11px) (:text-decoration :none)
                        <> $ str "|↗ " $ if
                          .blank? $ :source_domain item
                          , "|原文" (:source_domain item)
                      span $ {}
                  button $ {} (:class-name style/ghost-btn)
                    :style $ {} (:height |22px) (:font-size |11px) (:flex-shrink |0)
                    :inner-text "|查看详情 →"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :open-at-depth 0 $ :id item
                div
                  {} (:class-name |line-clamp-2)
                    :style $ {} (:font-size |15px) (:font-weight |650) (:color |#18181b) (:line-height |1.42) (:cursor :pointer)
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :open-at-depth 0 $ :id item
                  <> $ :title item
                if
                  not $ .blank? takeaway
                  div
                    {} (:class-name |line-clamp-2)
                      :style $ {} (:font-size |13px) (:color |#52525b) (:line-height |1.58) (:cursor :pointer)
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :open-at-depth 0 $ :id item
                    <> $ truncate-preview takeaway 160
                  span $ {}
                if has-footer?
                  div
                    {} $ :style $ {} (:display :flex) (:flex-wrap :wrap) (:align-items :center) (:gap |6px) (:padding-top |6px) (:border-top "|1px solid #f4f4f5")
                    if (> focal-count 0)
                      button $ {} (:class-name style/pill-btn)
                        :style $ {} (:height |22px) (:font-size |11px) (:padding "|0 8px")
                        :inner-text $ str "|🔍 " focal-count "| 个焦点"
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :open-at-depth 0 $ :id item
                      span $ {}
                    if (> rel-count 0)
                      button $ {} (:class-name style/ghost-btn)
                        :style $ {} (:height |22px) (:font-size |11px) (:padding "|0 8px")
                        :inner-text $ str "|⇄ " rel-count "| 条关联"
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :open-at-depth 0 $ :id item
                      span $ {}
                    if
                      not $ empty? visible-tags
                      render-tag-list visible-tags $ :search-query store
                      span $ {}
                  span $ {}
          :schema $ quote $ Fn app.types/Store app.types/CardItem String (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-overview-grid-stage $ %{} 'CodeEntry
          :code $ quote $ defn render-overview-grid-stage (store active-col-opt scoped-cards filtered-flat)
            let
                selected-col $ :selected-collection store
                is-news-col? $ match active-col-opt
                  (:some col)
                    = (:kind col) |news
                  (:none) false
              cond
                  or (= selected-col |news-hub) is-news-col?
                  render-news-feed-stage store active-col-opt
                (= selected-col |all) (render-topics-hub-stage store filtered-flat)
                true $ let
                    q $ .trim $ :search-query store
                    searching? $ not $ .blank? q
                    items $ if searching? filtered-flat $ root-cards-of scoped-cards
                  div
                    {} $ :class-name $ str-spaced style/overview-scroll "|stable-scroll pane-fade-in"
                    div
                      {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto 16px") (:display :flex) (:justify-content :space-between) (:align-items :baseline) (:gap |12px)
                      div
                        {} $ :style $ {} (:display :flex) (:align-items :baseline) (:gap |10px)
                        span
                          {} $ :style $ {} (:font-size |16px) (:font-weight |650) (:color |#18181b)
                          <> $ if searching?
                            str "|检索结果 (" (count items) "|)"
                            match active-col-opt
                              (:some col) (:title col)
                              (:none) "|全部话题总览"
                        span
                          {} $ :style $ {} (:font-size |12.5px) (:color |#71717a)
                          <> $ if searching? (str "|关键词: “" q "|”")
                            match active-col-opt
                              (:some col) (:summary col)
                              (:none)
                                str "|共 " (count items) "| 个顶层章节，点击任意卡片进入多栏展开阅读"
                      span
                        {} $ :style $ {} (:font-size |12px) (:color |#71717a) (:white-space :nowrap)
                        <> $ str (count items) "| 项入口 / " (count scoped-cards) "| 个总节点"
                    if (empty? items)
                      div
                        {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto") (:padding |32px) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:text-align :center) (:color |#71717a) (:font-size |13px)
                        <> "|当前条件下暂无卡片。"
                      list->
                        {} $ :class-name |overview-grid
                        map-indexed items $ fn (idx item)
                          fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                          let
                              has-sub? $ > (:child_count item) 0
                              preview $ truncate-preview (card-preview-text item) 110
                            [] (:id item)
                              div
                                {}
                                  :data-cid $ :id item
                                  :class-name style/overview-card
                                  :on-click $ fn (e d!)
                                    fn-type $ Fn respo.schema/RespoEvent
                                      Fn *dispatch-op $ -> Unit
                                      -> Unit
                                    d! $ app.types/Op :open-at-depth 0 $ :id item
                                div
                                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |6px)
                                  div
                                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px)
                                    span
                                      {} $ :style $ {} (:font-size |11px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                      <> $ pad-order-num $ + idx 1
                                    span
                                      {} $ :class-name style/gray-badge
                                      <> $ if
                                        = (:kind item) |deck
                                        str "|图文 "
                                          count $ :slides item
                                          , "| 节"
                                        kind-label $ :kind item
                                    if has-sub?
                                      span
                                        {} $ :class-name style/gray-badge
                                        <> $ str "|子目录 " $ :child_count item
                                      span $ {}
                                  span
                                    {} $ :style $ {} (:font-size |11.5px) (:color |#71717a)
                                    <> "|展开 →"
                                div
                                  {} (:class-name |line-clamp-2)
                                    :style $ {} (:font-size |14.5px) (:font-weight |650) (:color |#18181b) (:line-height |1.4)
                                  <> $ :title item
                                div
                                  {} (:class-name |line-clamp-2)
                                    :style $ {} (:font-size |12.5px) (:color |#71717a) (:line-height |1.55)
                                  <> preview
                                div
                                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:border-top "|1px solid #f4f4f5") (:padding-top |6px) (:font-size |11px) (:color |#a1a1aa)
                                  span
                                    {} $ :style $ {} (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                                    <> $ :collection_id item
                                  span
                                    {} $ :style $ {} (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace") (:flex-shrink |0)
                                    <> $ :id item
          :schema $ quote $ Fn app.types/Store (Option app.types/CollectionItem) (List app.types/CardItem) (List app.types/CardItem) (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-reading-card-pane $ %{} 'CodeEntry
          :code $ quote $ defn render-reading-card-pane (store card pane-idx next-open-opt)
            let
                all-cards $ :cards store
                open-depth $ + pane-idx 1
                direct-children $ children-of all-cards $ :id card
                related-list $ related-cards-of all-cards card
                resonant-list $ tag-resonant-cards-of all-cards card related-list
                nonce $ .unwrap-or
                  get (:frame-nonces store) (:id card)
                  , 0
                wide? $ .unwrap-or
                  get (:wide-panes store) (:id card)
                  , false
              div
                {}
                  :id $ str |pane-col- $ :id card
                  :data-cid $ :id card
                  :data-pdepth $ str pane-idx
                  :class-name $ if wide? (str-spaced style/reading-pane style/reading-pane-wide |pane-fade-in) (str-spaced style/reading-pane |pane-fade-in)
                div
                  {} $ :style $ {} (:padding "|14px 24px 12px") (:border-bottom "|1px solid #e4e4e7") (:background-color |#ffffff) (:display :flex) (:flex-direction :column) (:gap |8px)
                  div
                    {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                    div
                      {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px)
                      span
                        {} $ :class-name style/gray-badge
                        <> $ str "|第 " open-depth "| 层"
                      span
                        {} $ :class-name style/gray-badge
                        <> $ kind-label $ :kind card
                      if
                        not $ empty? direct-children
                        span
                          {} $ :class-name style/gray-badge
                          <> $ str "|子目录 " $ count direct-children
                        span $ {}
                    div
                      {} (:class-name |ai-context-ignore)
                        :style $ {} (:display :flex) (:gap |4px) (:align-items :center)
                      button $ {} (:class-name style/ghost-btn) (:inner-text "|引用")
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                            -> Unit
                            :features :io :js-ffi :state
                          let
                              snippet $ truncate-preview (card-preview-text card) 220
                              t $ api/make-button-target (:id card) |card -1 | -1 snippet
                            api/target-and-copy! store t |locate true "|已复制当前卡片定位（CLI focus 已同步）" d!
                      button $ {} (:class-name style/ghost-btn) (:inner-text "|联网深挖")
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                            -> Unit
                            :features :io :js-ffi :state
                          let
                              snippet $ truncate-preview
                                str (:title card) "| — " $ card-preview-text card
                                , 220
                              t $ api/make-button-target (:id card) |card -1 | -1 snippet
                            api/target-and-copy! store t |news-expand true "|已复制「联网深挖并挂载焦点子卡」提示词" d!
                      button $ {} (:class-name style/ghost-btn) (:inner-text "|+ 子项")
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :open-child-card-form $ :id card
                      button $ {}
                        :class-name $ if wide? (str-spaced style/ghost-btn style/pill-btn-selected) style/ghost-btn
                        :inner-text $ if wide? "|标准宽" "|加宽"
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :toggle-wide-pane $ :id card
                      button $ {} (:class-name style/ghost-btn) (:inner-text "|弹窗")
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :focus-card $ Some (:id card)
                      button $ {} (:class-name style/ghost-btn) (:inner-text "|✕")
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :close-from-depth pane-idx
                  div
                    {} $ :style $ {} (:font-size |18px) (:font-weight |650) (:color |#18181b) (:line-height |1.38)
                    <> $ :title card
                  if
                    or
                      not $ .blank? $ :date_key card
                      not $ .blank? $ :source_url card
                    div
                      {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |8px) (:flex-wrap :wrap)
                      if
                        not $ .blank? $ :date_key card
                        span
                          {} $ :class-name style/gray-badge
                          <> $ str "|日期 " $ :date_key card
                        span $ {}
                      if
                        not $ .blank? $ :source_url card
                        create-element :a
                          {}
                            :href $ :source_url card
                            :target |_blank
                            :rel "|noopener noreferrer"
                            :class-name style/ghost-btn
                            :style $ {} (:height |22px) (:text-decoration :none)
                          <> $ str "|↗ 查看原文出处 ("
                            if
                              .blank? $ :source_domain card
                              , "|外部链接" $ :source_domain card
                            , "|)"
                        span $ {}
                    span $ {}
                div
                  {} $ :class-name $ str-spaced style/pane-scroll-body |stable-scroll
                  if
                    not $ .blank? $ :question card
                    div
                      {} (:data-zone |question)
                        :style $ {} (:padding "|10px 14px") (:border-radius |6px) (:background-color |#fafafa) (:border-left "|3px solid #d4d4d8")
                      render-md-block (:question card) true
                    span $ {}
                  if
                    not $ empty? direct-children
                    render-inline-subdirectory store card direct-children open-depth next-open-opt
                    span $ {}
                  render-card-media-and-notes store card nonce false
                  if
                    not $ empty? related-list
                    div
                      {} $ :class-name style/subdir-box
                      span
                        {} $ :style $ {} (:font-size |12.5px) (:font-weight |600) (:color |#27272a)
                        <> $ str "|⇄ 显式关联节点 (" (count related-list) "|)"
                      list->
                        {} $ :class-name $ if
                          >= (count related-list) 4
                          , |subdir-grid-2col |subdir-grid-1col
                        map-indexed related-list $ fn (r-idx rel-card)
                          fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                          let
                              is-next? $ match next-open-opt
                                (:some nid)
                                  = nid $ :id rel-card
                                (:none) false
                              prov $ card-provenance-badge (:collections store) (:collection_id card) rel-card
                            [] (:id rel-card)
                              render-directory-item-row rel-card (+ r-idx 1) open-depth is-next? prov
                    span $ {}
                  if
                    not $ empty? resonant-list
                    div
                      {} $ :class-name style/subdir-box
                      span
                        {} $ :style $ {} (:font-size |12.5px) (:font-weight |600) (:color |#52525b)
                        <> $ str "|◈ 同标签跨期/跨专题关联追踪 (" (count resonant-list) "|)"
                      list->
                        {} $ :class-name $ if
                          >= (count resonant-list) 4
                          , |subdir-grid-2col |subdir-grid-1col
                        map-indexed resonant-list $ fn (r-idx res-card)
                          fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                          let
                              is-next? $ match next-open-opt
                                (:some nid)
                                  = nid $ :id res-card
                                (:none) false
                              prov $ card-provenance-badge (:collections store) (:collection_id card) res-card
                            [] (:id res-card)
                              render-directory-item-row res-card (+ r-idx 1) open-depth is-next? prov
                    span $ {}
                div
                  {} (:class-name |ai-context-ignore)
                    :style $ {} (:min-height |36px) (:padding "|6px 24px") (:border-top "|1px solid #e4e4e7") (:background-color |#fafafa) (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                  div
                    {} $ :style $ {} (:overflow :hidden) (:min-width |0)
                    render-tag-list (:tags card) (:search-query store)
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |8px) (:flex-shrink |0)
                    span
                      {} $ :style $ {} (:font-size |11px) (:color |#a1a1aa) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                      <> $ :id card
                    button $ {} (:class-name style/ghost-btn)
                      :style $ {} (:height |22px) (:font-size |11px) (:color |#71717a)
                      :inner-text "|删除"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
                          -> Unit
                          :features :io :js-ffi :state
                        api/remove-card! (:id card) d!
          :schema $ quote $ Fn app.types/Store app.types/CardItem Number (Option String) (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-sidebar $ %{} 'CodeEntry
          :code $ quote $ defn render-sidebar (store outline-entries)
            let
                selected-col $ :selected-collection store
                active-gk $ if (= selected-col |all) | $ match
                  find-collection (:collections store) selected-col
                  (:some c) (collection-group-key c)
                  (:none) |
                trail $ :pane-trail store
                col-form $ :col-form store
                s-filter $ .trim $ :sidebar-filter store
                filtered-cols $ if (.blank? s-filter) (:collections store)
                  filter (:collections store)
                    fn (c)
                      fn-type $ Fn app.types/CollectionItem $ -> Bool
                      or
                        ci-includes? (:title c) s-filter
                        ci-includes? (:topic c) s-filter
                        ci-includes?
                          topic-group-title $ collection-group-key c
                          , s-filter
                        ci-includes? (:id c) s-filter
                        any? (:tags c)
                          fn (t)
                            fn-type $ Fn String $ -> Bool
                            ci-includes? t s-filter
                news-cols $ filter filtered-cols $ fn (c)
                  fn-type $ Fn app.types/CollectionItem $ -> Bool
                  = (:kind c) |news
                topic-cols $ filter filtered-cols $ fn (c)
                  fn-type $ Fn app.types/CollectionItem $ -> Bool
                  not= (:kind c) |news
                all-topic-count $ count $ filter (:collections store)
                  fn (c)
                    fn-type $ Fn app.types/CollectionItem $ -> Bool
                    not= (:kind c) |news
                group-keys $ ordered-group-keys topic-cols
                filtered-outline $ if (.blank? s-filter) outline-entries $ filter outline-entries
                  fn (entry)
                    fn-type $ Fn app.types/TreeFlatEntry $ -> Bool
                    ci-includes?
                      :title $ :card entry
                      , s-filter
                outline-fold-key |sidebar:outline-collapsed
                outline-collapsed? $ .unwrap-or
                  get (:expanded-media store) outline-fold-key
                  , false
              div
                {} $ :class-name $ str-spaced style/sidebar |stable-scroll
                div
                  {} $ :style $ {} (:height |32px) (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding "|0 4px")
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |8px)
                    span
                      {} $ :style $ {} (:font-size |14.5px) (:font-weight |650) (:color |#18181b)
                      <> "|Crawler Shell"
                    span
                      {} $ :class-name style/gray-badge
                      <> $ str
                        :total_collections $ :stats store
                        , "| 专题"
                  button $ {} (:class-name style/ghost-btn) (:inner-text "|收起侧栏")
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :toggle-sidebar
                div
                  {} $ :style $ {} (:display :flex) (:gap |4px) (:align-items :center)
                  input $ {} (:class-name style/light-input)
                    :style $ {} (:flex |1) (:min-width |0)
                    :value $ :sidebar-filter store
                    :placeholder "|快速筛选专题或章节..."
                    :on-input $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :set-sidebar-filter $ respo.core/event-value e
                  if
                    not $ .blank? s-filter
                    button $ {} (:class-name style/ghost-btn)
                      :style $ {} (:height |30px) (:padding "|0 8px")
                      :inner-text "|✕"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :set-sidebar-filter |
                    span $ {}
                div
                  {}
                    :class-name $ if (= selected-col |news-hub) (str-spaced style/col-item style/col-item-active) style/col-item
                    :style $ {} (:border "|1px solid #e4e4e7")
                      :background-color $ if (= selected-col |news-hub) |#e4e4e7 |#ffffff
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :select-collection |news-hub
                  span
                    {} $ :style $ {} (:font-size |12.5px) (:font-weight |600)
                    <> "|📰 每日简报总览"
                  span
                    {} $ :style $ {} (:font-size |11px) (:color |#52525b) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                    <> $ str $ :news_items (:stats store)
                render-sidebar-daily-news-section store
                div
                  {}
                    :class-name $ if (= selected-col |all) (str-spaced style/col-item style/col-item-active) style/col-item
                    :style $ {} (:border "|1px solid #e4e4e7")
                      :background-color $ if (= selected-col |all) |#e4e4e7 |#ffffff
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :select-collection |all
                  span
                    {} $ :style $ {} (:font-size |12.5px) (:font-weight |600)
                    <> "|⊞ 知识专题总目录"
                  span
                    {} $ :style $ {} (:font-size |11px) (:color |#52525b) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                    <> $ str all-topic-count
                if
                  not $ empty? news-cols
                  div
                    {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:padding-top |2px)
                    div
                      {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding "|0 4px")
                      span
                        {} $ :style $ {} (:font-size |11px) (:font-weight |600) (:color |#71717a)
                        <> $ str "|新闻分类频道 (" (count news-cols) "|)"
                    create-element-list :div
                      {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px)
                      map news-cols $ fn (nc)
                        fn-type $ Fn app.types/CollectionItem $ -> (JsNullish respo.schema/ChildNode)
                        let
                            active? $ = selected-col $ :id nc
                          div
                            {}
                              :class-name $ if active? (str-spaced style/col-item style/col-item-active) style/col-item
                              :style $ {} $ :height |27px
                              :on-click $ fn (e d!)
                                fn-type $ Fn respo.schema/RespoEvent
                                  Fn *dispatch-op $ -> Unit
                                  -> Unit
                                d! $ app.types/Op :select-collection $ :id nc
                            span
                              {} $ :style $ {} (:font-size |12px)
                                :font-weight $ if active? |600 |450
                                :white-space :nowrap
                                :overflow :hidden
                                :text-overflow :ellipsis
                              <> $ :title nc
                            span
                              {} $ :style $ {} (:font-size |10.5px) (:color |#71717a) (:flex-shrink |0) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                              <> $ str $ :card_count nc
                  span $ {}
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding "|2px 4px 0")
                  span
                    {} $ :style $ {} (:font-size |11px) (:font-weight |600) (:color |#71717a)
                    <> $ str "|按领域分组 (" (count group-keys) "|)"
                  button $ {} (:class-name style/ghost-btn)
                    :style $ {} (:height |22px) (:font-size |11px)
                    :inner-text "|+ 新建话题"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :toggle-col-form $ not (:open? col-form)
                if (:open? col-form) (render-col-drawer col-form)
                  span $ {}
                create-element-list :div
                  {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |4px)
                  map group-keys $ fn (gk)
                    fn-type $ Fn String $ -> (JsNullish respo.schema/ChildNode)
                    let
                        group-cols $ filter topic-cols $ fn (c)
                          fn-type $ Fn app.types/CollectionItem $ -> Bool
                          = (collection-group-key c) gk
                        default-collapsed? $ and (not= gk |pinned) (not= gk active-gk)
                        stored-opt $ get (:collapsed-groups store) gk
                        collapsed? $ if
                          not $ .blank? s-filter
                          , false $ .unwrap-or stored-opt default-collapsed?
                        has-active-col? $ = gk active-gk
                      div
                        {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px)
                        div
                          {}
                            :style $ {} (:height |26px) (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding "|0 6px") (:border-radius |5px)
                              :background-color $ if has-active-col? |#f4f4f5 |transparent
                              :cursor :pointer
                              :font-size |11.5px
                              :font-weight |600
                              :color $ if has-active-col? |#18181b |#52525b
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :set-topic-group-collapsed gk $ not collapsed?
                          span ({})
                            <> $ str (if collapsed? "|▸ " "|▾ ") (topic-group-title gk)
                          span
                            {} $ :style $ {} (:font-size |10.5px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                            <> $ str $ count group-cols
                        if collapsed?
                          span $ {}
                          create-element-list :div
                            {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:padding-left |6px)
                            map group-cols $ fn (col)
                              fn-type $ Fn app.types/CollectionItem $ -> (JsNullish respo.schema/ChildNode)
                              let
                                  active? $ = selected-col $ :id col
                                div
                                  {}
                                    :class-name $ if active? (str-spaced style/col-item style/col-item-active) style/col-item
                                    :style $ {} $ :height |27px
                                    :on-click $ fn (e d!)
                                      fn-type $ Fn respo.schema/RespoEvent
                                        Fn *dispatch-op $ -> Unit
                                        -> Unit
                                      d! $ app.types/Op :select-collection $ :id col
                                  span
                                    {} $ :style $ {} (:font-size |12px)
                                      :font-weight $ if active? |600 |450
                                      :white-space :nowrap
                                      :overflow :hidden
                                      :text-overflow :ellipsis
                                    <> $ :title col
                                  span
                                    {} $ :style $ {} (:font-size |10.5px) (:color |#71717a) (:flex-shrink |0) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                    <> $ str $ :card_count col
                if (= selected-col |all)
                  span $ {}
                  if
                    or (= selected-col |news-hub)
                      match
                        find-collection (:collections store) selected-col
                        (:some c)
                          = (:kind c) |news
                        (:none) false
                    render-sidebar-day-outline store
                    div
                      {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |4px) (:flex |1)
                      div
                        {} $ :style $ {} (:margin-top |4px) (:padding-top |8px) (:border-top "|1px solid #e4e4e7") (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding-left |4px) (:padding-right |4px)
                        div
                          {}
                            :style $ {} (:font-size |11px) (:font-weight |600) (:color |#71717a) (:cursor :pointer)
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :toggle-media-expanded outline-fold-key
                          <> $ str (if outline-collapsed? "|▸ " "|▾ ") "|当前话题章节树 (" (count filtered-outline) "|)"
                        if
                          not $ empty? trail
                          button $ {} (:class-name style/ghost-btn)
                            :style $ {} (:height |20px) (:padding "|0 6px") (:font-size |10.5px)
                            :inner-text "|话题栅格"
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :navigate-card None
                          span $ {}
                      if outline-collapsed?
                        span $ {}
                        list->
                          {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:flex |1)
                          map filtered-outline $ fn (entry)
                            fn-type $ Fn app.types/TreeFlatEntry $ -> (Tuple String respo.schema/Element)
                            let
                                c $ :card entry
                                depth $ :depth entry
                                in-trail? $ trail-contains? trail $ :id c
                                indent-px $ + 8 $ * depth 12
                                has-sub? $ > (:child_count c) 0
                              [] (:id c)
                                div
                                  {}
                                    :class-name $ if in-trail? (str-spaced style/tree-node style/tree-node-active) style/tree-node
                                    :style $ {} $ :padding-left (str indent-px |px)
                                    :on-click $ fn (e d!)
                                      fn-type $ Fn respo.schema/RespoEvent
                                        Fn *dispatch-op $ -> Unit
                                        -> Unit
                                      d! $ app.types/Op :navigate-card $ Some (:id c)
                                      api/scroll-pane-into-view! $ str |pane-col- $ :id c
                                  div
                                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:overflow :hidden)
                                    span
                                      {} $ :style $ {} (:color |#71717a) (:font-size |11px) (:flex-shrink |0)
                                      <> $ if has-sub? "|▸" "|·"
                                    span
                                      {} $ :style $ {} (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                                      <> $ :title c
                                  if has-sub?
                                    span
                                      {} $ :style $ {} (:font-size |10.5px) (:color |#71717a) (:flex-shrink |0) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                      <> $ str $ :child_count c
                                    span $ {}
          :schema $ quote $ Fn app.types/Store (List app.types/TreeFlatEntry) (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-sidebar-daily-news-section $ %{} 'CodeEntry
          :code $ quote $ defn render-sidebar-daily-news-section (store)
            let
                all-news $ all-news-items-in-scope (:collections store) (:cards store) |news-hub
                all-dates $ unique-sorted-dates all-news
                date-counts $ count-news-by-date all-news
                eff-date $ resolve-effective-news-date (:selected-news-date store) all-dates false
                selected-col $ :selected-collection store
                recent-dates $ slice all-dates 0 $ Some
                  if
                    > (count all-dates) 8
                    , 8 $ count all-dates
                collapsed? $ .unwrap-or
                  get (:collapsed-groups store) |__news_dates__
                  , false
              if (empty? recent-dates)
                span $ {}
                div
                  {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:padding-top |2px)
                  div
                    {}
                      :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding "|4px 4px") (:cursor :pointer) (:border-radius |6px)
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-topic-group |__news_dates__
                    span
                      {} $ :style $ {} (:font-size |11px) (:font-weight |600) (:color |#71717a)
                      <> $ str (if collapsed? "|▸ " "|▾ ") "|📅 按日期看简报 (" (count all-dates) "| 天)"
                  if collapsed?
                    span $ {}
                    list->
                      {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px)
                      map recent-dates $ fn (dk)
                        fn-type $ Fn String $ -> (Tuple String respo.schema/Element)
                        let
                            active? $ and (= selected-col |news-hub) (= eff-date dk)
                            cnt $ .unwrap-or (get date-counts dk) 0
                          [] (str |sday: dk)
                            div
                              {}
                                :class-name $ if active? (str-spaced style/col-item style/col-item-active) style/col-item
                                :style $ {} $ :padding "|5px 8px"
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :select-news-day dk
                              span
                                {} $ :style $ {} (:font-size |12px) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                  :font-weight $ if active? |650 |500
                                <> dk
                              span
                                {} $ :style $ {} (:font-size |11px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                                <> $ str cnt
          :schema $ quote $ Fn app.types/Store (-> respo.schema/Element) (:features :js-ffi)
        'render-sidebar-day-outline $ %{} 'CodeEntry
          :code $ quote $ defn render-sidebar-day-outline (store)
            let
                selected-col $ :selected-collection store
                all-cols $ :collections store
                all-cards $ :cards store
                scope-news $ all-news-items-in-scope all-cols all-cards selected-col
                all-dates $ unique-sorted-dates scope-news
                eff-date $ resolve-effective-news-date (:selected-news-date store) all-dates false
                day-news $ filter scope-news $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  or (= eff-date |all)
                    = (:date_key c) eff-date
                s-filter $ .trim $ :sidebar-filter store
                visible-news $ if (.blank? s-filter) day-news $ filter day-news
                  fn (c)
                    fn-type $ Fn app.types/CardItem $ -> Bool
                    ci-includes? (:title c) s-filter
                trail $ :pane-trail store
                fold-key |sidebar:outline-collapsed
                collapsed? $ .unwrap-or
                  get (:expanded-media store) fold-key
                  , false
              div
                {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |4px) (:flex |1)
                div
                  {} $ :style $ {} (:margin-top |4px) (:padding-top |8px) (:border-top "|1px solid #e4e4e7") (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding-left |4px) (:padding-right |4px)
                  div
                    {}
                      :style $ {} (:display :flex) (:align-items :center) (:gap |4px) (:cursor :pointer) (:font-size |11px) (:font-weight |600) (:color |#52525b)
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-media-expanded fold-key
                    <> $ str (if collapsed? "|▸ " "|▾ ") "|当日新闻 ("
                      if (= eff-date |all) "|全部" eff-date
                      , "| · " (count visible-news) "|)"
                  if
                    not $ empty? trail
                    button $ {} (:class-name style/ghost-btn)
                      :style $ {} (:height |20px) (:padding "|0 6px") (:font-size |10.5px)
                      :inner-text "|返回总览"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :navigate-card None
                    span $ {}
                if collapsed?
                  span $ {}
                  list->
                    {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |2px) (:flex |1)
                    map visible-news $ fn (item)
                      fn-type $ Fn app.types/CardItem $ -> (Tuple String respo.schema/Element)
                      let
                          in-trail? $ any? trail $ fn (tid)
                            fn-type $ Fn String $ -> Bool
                            = tid $ :id item
                        []
                          str |sn: $ :id item
                          div
                            {}
                              :class-name $ if in-trail? (str-spaced style/col-item style/col-item-active) style/col-item
                              :style $ {} $ :padding-left |8px
                              :on-click $ fn (e d!)
                                fn-type $ Fn respo.schema/RespoEvent
                                  Fn *dispatch-op $ -> Unit
                                  -> Unit
                                d! $ app.types/Op :open-at-depth 0 $ :id item
                            span
                              {} $ :style $ {} (:font-size |11px) (:color |#a1a1aa) (:flex-shrink |0)
                              <> "|·"
                            span
                              {} $ :style $ {} (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis) (:min-width |0)
                              <> $ :title item
          :schema $ quote $ Fn app.types/Store (-> respo.schema/Element) (:features :js-ffi)
        'render-skeleton-overview $ %{} 'CodeEntry
          :code $ quote $ defn render-skeleton-overview ()
            div
              {} $ :class-name $ str-spaced style/overview-scroll |stable-scroll
              create-element-list :div
                {} $ :class-name |overview-grid
                map (range 9)
                  fn (idx)
                    fn-type $ Fn Number $ -> (JsNullish respo.schema/ChildNode)
                    div
                      {}
                        :key $ str idx
                        :class-name style/overview-card
                      div
                        {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center)
                        div $ {} (:class-name |skeleton-block)
                          :style $ {} (:width |72px) (:height |16px)
                        div $ {} (:class-name |skeleton-block)
                          :style $ {} (:width |40px) (:height |14px)
                      div $ {} (:class-name |skeleton-block)
                        :style $ {} (:width |86%) (:height |20px)
                      div
                        {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |6px) (:padding-top |4px)
                        div $ {} (:class-name |skeleton-block)
                          :style $ {} (:width |100%) (:height |13px)
                        div $ {} (:class-name |skeleton-block)
                          :style $ {} (:width |68%) (:height |13px)
                      div $ {} (:class-name |skeleton-block)
                        :style $ {} (:width |110px) (:height |14px)
          :schema $ quote $ Fn (-> respo.schema/Element)
        'render-tag-list $ %{} 'CodeEntry
          :code $ quote $ defn render-tag-list (tags active-query)
            let
                aq $ ascii-lower $ .trim active-query
              create-element-list :div
                {} (:class-name |ai-context-ignore)
                  :style $ {} (:display :flex) (:flex-wrap :wrap) (:gap |4px)
                map tags $ fn (tag)
                  fn-type $ Fn String $ -> (JsNullish respo.schema/ChildNode)
                  let
                      clean $ .trim tag
                      active? $ and
                        not $ .blank? aq
                        = aq $ ascii-lower clean
                    button $ {}
                      :class-name $ if active? (str-spaced style/ghost-btn style/pill-btn-selected) style/ghost-btn
                      :style $ {} (:height |20px) (:padding "|0 6px") (:font-size |11px)
                      :title "|点击按此标签进行跨期与跨专题反查"
                      :inner-text $ str |# clean
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :set-search $ if active? | clean
          :schema $ quote $ Fn (List String) String (-> respo.schema/Element)
        'render-topbar $ %{} 'CodeEntry
          :code $ quote $ defn render-topbar (store active-col-opt active-card-opt)
            let
                trail $ :pane-trail store
                all-cards $ :cards store
                card-form $ :card-form store
                parent-target $ match active-card-opt
                  (:some c) (:id c)
                  (:none) |
              div
                {} $ :class-name style/topbar
                div
                  {} (:class-name |thin-x-scroll)
                    :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:min-width |0)
                  if
                    not $ :sidebar-open? store
                    button $ {} (:class-name style/pill-btn) (:inner-text "|展开侧栏")
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-sidebar
                    span $ {}
                  button $ {}
                    :class-name $ if
                      = (:selected-collection store) |news-hub
                      str-spaced style/ghost-btn style/pill-btn-selected
                      , style/ghost-btn
                    :inner-text "|每日简报"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :select-collection |news-hub
                  button $ {}
                    :class-name $ if
                      = (:selected-collection store) |all
                      str-spaced style/ghost-btn style/pill-btn-selected
                      , style/ghost-btn
                    :inner-text "|知识专题"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :select-collection |all
                  match active-col-opt
                    (:some col)
                      div
                        {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |5px) (:flex-shrink |0)
                        span
                          {} $ :style $ {} (:color |#d4d4d8) (:font-size |12px)
                          <> |/
                        button $ {}
                          :class-name $ if (empty? trail) (str-spaced style/ghost-btn style/pill-btn-selected) style/ghost-btn
                          :inner-text $ truncate-preview (:title col) 24
                          :on-click $ fn (e d!)
                            fn-type $ Fn respo.schema/RespoEvent
                              Fn *dispatch-op $ -> Unit
                              -> Unit
                            if (empty? trail) &unit $ d! $ app.types/Op :navigate-card None
                    (:none)
                      span $ {}
                  create-element-list :div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |5px) (:flex-shrink |0)
                    map-indexed trail $ fn (idx cid)
                      fn-type $ Fn Number String $ -> (JsNullish respo.schema/ChildNode)
                      let
                          is-last? $ = (+ idx 1) (count trail)
                          c-title $ match (find-card all-cards cid)
                            (:some c)
                              truncate-preview (:title c) 20
                            (:none) cid
                        div
                          {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |5px) (:flex-shrink |0)
                          span
                            {} $ :style $ {} (:color |#d4d4d8) (:font-size |12px)
                            <> |/
                          button $ {}
                            :class-name $ if is-last? (str-spaced style/ghost-btn style/pill-btn-selected) style/ghost-btn
                            :inner-text $ str (+ idx 1) "|. " c-title
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              api/scroll-pane-into-view! $ str |pane-col- cid
                div
                  {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:flex-shrink |0)
                  if
                    not $ .blank? $ :notice store
                    span
                      {} $ :style $ {} (:font-size |12px) (:color |#52525b) (:max-width |180px) (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                      <> $ :notice store
                    span $ {}
                  input $ {} (:id |cs-global-search) (:class-name style/light-input)
                    :style $ {} (:width |218px) (:height |28px)
                    :value $ :search-query store
                    :placeholder $ cond
                        = (:selected-collection store) |news-hub
                        , "|检索简讯 / 标签 (按 / 聚焦)..."
                      (= (:selected-collection store) |all)
                        , "|检索话题 / 章节 (按 / 聚焦)..."
                      true "|检索当前话题 / 标签 (按 /)..."
                    :on-input $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :set-search $ respo.core/event-value e
                  if
                    not $ .blank? $ :search-query store
                    button $ {} (:class-name style/ghost-btn) (:inner-text "|清空检索")
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :set-search |
                    span $ {}
                  if
                    not $ empty? trail
                    button $ {} (:class-name style/pill-btn) (:inner-text "|话题栅格")
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :navigate-card None
                    span $ {}
                  if
                    not= (:selected-collection store) |all
                    button $ {}
                      :class-name $ if (:auto-sync? store) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                      :inner-text $ if (:auto-sync? store) "|实时同步" "|同步暂停"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-auto-sync
                    button $ {}
                      :class-name $ if (:auto-sync? store) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                      :inner-text $ if (:auto-sync? store) "|实时同步" "|同步暂停"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-auto-sync
                  if
                    not= (:selected-collection store) |all
                    button $ {} (:class-name style/pill-btn)
                      :inner-text $ match active-card-opt
                        (:some _) "|+ 新增子项"
                        (:none) "|+ 新建卡片"
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        if (:open? card-form)
                          d! $ app.types/Op :toggle-card-form false
                          d! $ app.types/Op :open-child-card-form parent-target
                    button $ {} (:class-name style/pill-btn) (:inner-text "|+ 新建话题")
                      :on-click $ fn (e d!)
                        fn-type $ Fn respo.schema/RespoEvent
                          Fn *dispatch-op $ -> Unit
                          -> Unit
                        d! $ app.types/Op :toggle-col-form $ not
                          :open? $ :col-form store
          :schema $ quote $ Fn app.types/Store (Option app.types/CollectionItem) (Option app.types/CardItem) (-> respo.schema/Element) (:features :io :js-ffi :state) (:open :decode)
        'render-topic-hub-card $ %{} 'CodeEntry
          :code $ quote $ defn render-topic-hub-card (col idx)
            let
                gk $ collection-group-key col
                top-tags $ slice (:tags col) 0 $ Some
                  if
                    >
                      count $ :tags col
                      , 3
                    , 3 $ count $ :tags col
              div
                {} (:class-name style/overview-card)
                  :on-click $ fn (e d!)
                    fn-type $ Fn respo.schema/RespoEvent
                      Fn *dispatch-op $ -> Unit
                      -> Unit
                    d! $ app.types/Op :select-collection $ :id col
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |6px)
                  div
                    {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px) (:min-width |0)
                    span
                      {} $ :style $ {} (:font-size |11px) (:color |#71717a) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace")
                      <> $ pad-order-num idx
                    span
                      {} $ :class-name style/gray-badge
                      <> $ topic-group-title gk
                    span
                      {} $ :class-name style/gray-badge
                      <> $ str (:card_count col) "| 节点"
                  span
                    {} $ :style $ {} (:font-size |11.5px) (:color |#52525b) (:flex-shrink |0)
                    <> "|进入 →"
                div
                  {} (:class-name |line-clamp-2)
                    :style $ {} (:font-size |14.5px) (:font-weight |650) (:color |#18181b) (:line-height |1.38)
                  <> $ :title col
                div
                  {} (:class-name |line-clamp-2)
                    :style $ {} (:font-size |12.3px) (:color |#71717a) (:line-height |1.52)
                  <> $ if
                    .blank? $ :summary col
                    :id col
                    :summary col
                div
                  {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px) (:border-top "|1px solid #f4f4f5") (:padding-top |6px) (:overflow :hidden)
                  div
                    {} $ :style $ {} (:display :flex) (:gap |4px) (:overflow :hidden) (:min-width |0)
                    create-element-list :div
                      {} $ :style $ {} (:display :flex) (:gap |4px) (:overflow :hidden)
                      map top-tags $ fn (t)
                        fn-type $ Fn String $ -> (JsNullish respo.schema/ChildNode)
                        span
                          {} $ :style $ {} (:font-size |10.5px) (:color |#71717a) (:white-space :nowrap)
                          <> $ str |# t
                  span
                    {} $ :style $ {} (:font-size |10.5px) (:color |#a1a1aa) (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace") (:flex-shrink |0)
                    <> $ :id col
          :schema $ quote $ Fn app.types/CollectionItem Number (-> respo.schema/Element)
        'render-topic-root-pane $ %{} 'CodeEntry
          :code $ quote $ defn render-topic-root-pane (store active-col-opt scoped-cards filtered-flat)
            let
                selected-col $ :selected-collection store
                all-cols $ :collections store
                all-cards $ :cards store
                q $ .trim $ :search-query store
                searching? $ not $ .blank? q
                is-news-col? $ match active-col-opt
                  (:some col)
                    = (:kind col) |news
                  (:none) false
                news-mode? $ or (= selected-col |news-hub) is-news-col?
                col-title-map $ if (= selected-col |news-hub)
                  foldl all-cols ({})
                    fn (acc c)
                      fn-type $ Fn (Map String String) app.types/CollectionItem $ -> (Map String String)
                      assoc acc (:id c) (:title c)
                  {}
                scope-news $ if news-mode? (all-news-items-in-scope all-cols all-cards selected-col) ([])
                all-dates $ if news-mode? (unique-sorted-dates scope-news) ([])
                eff-date $ if news-mode?
                  resolve-effective-news-date (:selected-news-date store) all-dates searching?
                  , |all
                day-news $ if news-mode?
                  filter scope-news $ fn (c)
                    fn-type $ Fn app.types/CardItem $ -> Bool
                    or (= eff-date |all)
                      = (:date_key c) eff-date
                  []
                roots $ if news-mode? ([]) (root-cards-of scoped-cards)
                items $ if searching? filtered-flat $ if news-mode? day-news roots
                trail $ :pane-trail store
                first-open-opt $ first trail
              div
                {} (:id |pane-root-dir) (:class-name style/dir-pane)
                div
                  {} $ :style $ {} (:height |48px) (:padding "|0 14px") (:border-bottom "|1px solid #e4e4e7") (:background-color |#fafafa) (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |8px)
                  span
                    {} $ :style $ {} (:font-size |13px) (:font-weight |650) (:color |#18181b) (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                    <> $ if searching?
                      str "|检索结果 (" (count items) "|)"
                      cond
                          = selected-col |news-hub
                          str "|📅 "
                            if (= eff-date |all) "|全部简报" eff-date
                            , "| (" (count items) "|)"
                        is-news-col? $ match active-col-opt
                          (:some col)
                            str (:title col) "| · " $ if (= eff-date |all) "|全部" eff-date
                          (:none) "|频道简报"
                        true $ match active-col-opt
                          (:some col) (:title col)
                          (:none) "|话题入口目录"
                  button $ {} (:class-name style/ghost-btn)
                    :inner-text $ if news-mode? "|返回简报总览" "|返回栅格总览"
                    :on-click $ fn (e d!)
                      fn-type $ Fn respo.schema/RespoEvent
                        Fn *dispatch-op $ -> Unit
                        -> Unit
                      d! $ app.types/Op :navigate-card None
                div
                  {} (:class-name |stable-scroll)
                    :style $ {} (:overflow-y :auto) (:overflow-x :hidden) (:padding "|10px 10px 24px") (:display :flex) (:flex-direction :column) (:gap |6px) (:background-color |#ffffff)
                  list->
                    {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |6px)
                    map-indexed items $ fn (idx item)
                      fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                      let
                          is-open? $ match first-open-opt
                            (:some fid)
                              = fid $ :id item
                            (:none) false
                          prov $ if (= selected-col |news-hub)
                            .unwrap-or
                              get col-title-map $ :collection_id item
                              :collection_id item
                            :date_key item
                        [] (:id item)
                          render-directory-item-row item (+ idx 1) 0 is-open? prov
          :schema $ quote $ Fn app.types/Store (Option app.types/CollectionItem) (List app.types/CardItem) (List app.types/CardItem) (-> respo.schema/Element) (:features :js-ffi)
        'render-topics-hub-stage $ %{} 'CodeEntry
          :code $ quote $ defn render-topics-hub-stage (store filtered-flat)
            let
                all-cols $ filter (:collections store)
                  fn (c)
                    fn-type $ Fn app.types/CollectionItem $ -> Bool
                    not= (:kind c) |news
                selected-dom $ :selected-domain store
                q $ .trim $ :search-query store
                searching? $ not $ .blank? q
                all-domains $ ordered-group-keys all-cols
                matching-cols $ filter all-cols $ fn (c)
                  fn-type $ Fn app.types/CollectionItem $ -> Bool
                  collection-matches? c selected-dom q
                domain-cards $ if (= selected-dom |all) filtered-flat $ filter filtered-flat
                  fn (card)
                    fn-type $ Fn app.types/CardItem $ -> Bool
                    match
                      find-collection all-cols $ :collection_id card
                      (:some col)
                        = (collection-group-key col) selected-dom
                      (:none) false
                capped-cards $ slice domain-cards 0 $ Some
                  if
                    > (count domain-cards) 36
                    , 36 $ count domain-cards
              div
                {} $ :class-name $ str-spaced style/overview-scroll "|stable-scroll pane-fade-in"
                div
                  {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto 14px") (:display :flex) (:flex-direction :column) (:gap |12px)
                  div
                    {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :baseline) (:gap |12px) (:flex-wrap :wrap)
                    div
                      {} $ :style $ {} (:display :flex) (:align-items :baseline) (:gap |10px) (:flex-wrap :wrap)
                      span
                        {} $ :style $ {} (:font-size |17px) (:font-weight |650) (:color |#18181b)
                        <> $ if searching? (str "|全局话题与章节检索") "|全部话题总目录"
                      span
                        {} $ :style $ {} (:font-size |12.5px) (:color |#71717a)
                        <> $ if searching?
                          str "|关键词 “" q "|” · 匹配 " (count matching-cols) "| 个专题、" (count domain-cards) "| 张卡片"
                          , "|按领域归档整理，点击任意专题卡片即可一键进入多栏阅读"
                    span
                      {} $ :style $ {} (:font-size |12px) (:color |#71717a) (:white-space :nowrap)
                      <> $ str (count matching-cols) "| / " (count all-cols) "| 专题 · 共 "
                        :total_cards $ :stats store
                        , "| 节点"
                  create-element-list :div
                    {} $ :style $ {} (:display :flex) (:flex-wrap :wrap) (:gap |6px) (:align-items :center)
                    concat
                      [] $ button $ {}
                        :class-name $ if (= selected-dom |all) (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                        :inner-text $ str "|全部领域 (" (count all-cols) "|)"
                        :on-click $ fn (e d!)
                          fn-type $ Fn respo.schema/RespoEvent
                            Fn *dispatch-op $ -> Unit
                            -> Unit
                          d! $ app.types/Op :select-domain |all
                      map all-domains $ fn (gk)
                        fn-type $ Fn String $ -> (JsNullish respo.schema/ChildNode)
                        let
                            cnt $ count $ filter all-cols
                              fn (c)
                                fn-type $ Fn app.types/CollectionItem $ -> Bool
                                = (collection-group-key c) gk
                            sel? $ = selected-dom gk
                          button $ {}
                            :class-name $ if sel? (str-spaced style/pill-btn style/pill-btn-selected) style/pill-btn
                            :inner-text $ str (topic-group-title gk) "| (" cnt "|)"
                            :on-click $ fn (e d!)
                              fn-type $ Fn respo.schema/RespoEvent
                                Fn *dispatch-op $ -> Unit
                                -> Unit
                              d! $ app.types/Op :select-domain gk
                if
                  and (not searching?) (= selected-dom |all)
                  create-element-list :div
                    {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto") (:display :flex) (:flex-direction :column) (:gap |24px)
                    map all-domains $ fn (gk)
                      fn-type $ Fn String $ -> (JsNullish respo.schema/ChildNode)
                      let
                          sec-cols $ filter matching-cols $ fn (c)
                            fn-type $ Fn app.types/CollectionItem $ -> Bool
                            = (collection-group-key c) gk
                        if (empty? sec-cols)
                          span $ {}
                          div
                            {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |10px)
                            div
                              {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:padding-bottom |6px) (:border-bottom "|1px solid #e4e4e7")
                              div
                                {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |8px)
                                span
                                  {} $ :style $ {} (:font-size |14px) (:font-weight |650) (:color |#18181b)
                                  <> $ topic-group-title gk
                                span
                                  {} $ :class-name style/gray-badge
                                  <> $ str (count sec-cols) "| 个专题"
                              button $ {} (:class-name style/ghost-btn) (:inner-text "|仅看此领域")
                                :on-click $ fn (e d!)
                                  fn-type $ Fn respo.schema/RespoEvent
                                    Fn *dispatch-op $ -> Unit
                                    -> Unit
                                  d! $ app.types/Op :select-domain gk
                            list->
                              {} $ :class-name |overview-grid
                              map-indexed sec-cols $ fn (idx col)
                                fn-type $ Fn Number app.types/CollectionItem $ -> (Tuple String respo.schema/Element)
                                [] (:id col)
                                  render-topic-hub-card col $ + idx 1
                  div
                    {} $ :style $ {} (:max-width |1440px) (:margin "|0 auto") (:display :flex) (:flex-direction :column) (:gap |24px)
                    if (empty? matching-cols)
                      if searching?
                        span $ {}
                        div
                          {} $ :style $ {} (:padding |32px) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:text-align :center) (:color |#71717a) (:font-size |13px)
                          <> "|该领域下暂无话题。"
                      div
                        {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |10px)
                        if searching?
                          div
                            {} $ :style $ {} (:font-size |13.5px) (:font-weight |650) (:color |#18181b)
                            <> $ str "|匹配专题 (" (count matching-cols) "|)"
                          span $ {}
                        list->
                          {} $ :class-name |overview-grid
                          map-indexed matching-cols $ fn (idx col)
                            fn-type $ Fn Number app.types/CollectionItem $ -> (Tuple String respo.schema/Element)
                            [] (:id col)
                              render-topic-hub-card col $ + idx 1
                    if searching?
                      if (empty? capped-cards)
                        if (empty? matching-cols)
                          div
                            {} $ :style $ {} (:padding |32px) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:text-align :center) (:color |#71717a) (:font-size |13px)
                            <> $ str "|未找到与 “" q "|” 相关的话题或章节卡片。"
                          span $ {}
                        div
                          {} $ :style $ {} (:display :flex) (:flex-direction :column) (:gap |10px)
                          div
                            {} $ :style $ {} (:font-size |13.5px) (:font-weight |650) (:color |#18181b)
                            <> $ str "|匹配章节与卡片 (" (count domain-cards) "|)"
                          list->
                            {} $ :class-name |overview-grid
                            map-indexed capped-cards $ fn (idx item)
                              fn-type $ Fn Number app.types/CardItem $ -> (Tuple String respo.schema/Element)
                              let
                                  preview $ truncate-preview (card-preview-text item) 110
                                [] (:id item)
                                  div
                                    {}
                                      :data-cid $ :id item
                                      :class-name style/overview-card
                                      :on-click $ fn (e d!)
                                        fn-type $ Fn respo.schema/RespoEvent
                                          Fn *dispatch-op $ -> Unit
                                          -> Unit
                                        d! $ app.types/Op :navigate-card $ Some (:id item)
                                    div
                                      {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:gap |6px)
                                      div
                                        {} $ :style $ {} (:display :flex) (:align-items :center) (:gap |6px)
                                        span
                                          {} $ :class-name style/gray-badge
                                          <> $ kind-label $ :kind item
                                        if
                                          > (:child_count item) 0
                                          span
                                            {} $ :class-name style/gray-badge
                                            <> $ str "|子目录 " $ :child_count item
                                          span $ {}
                                      span
                                        {} $ :style $ {} (:font-size |11.5px) (:color |#71717a)
                                        <> "|跳转阅读 →"
                                    div
                                      {} (:class-name |line-clamp-2)
                                        :style $ {} (:font-size |14px) (:font-weight |650) (:color |#18181b) (:line-height |1.4)
                                      <> $ :title item
                                    div
                                      {} (:class-name |line-clamp-2)
                                        :style $ {} (:font-size |12.3px) (:color |#71717a) (:line-height |1.52)
                                      <> preview
                                    div
                                      {} $ :style $ {} (:display :flex) (:justify-content :space-between) (:align-items :center) (:border-top "|1px solid #f4f4f5") (:padding-top |6px) (:font-size |11px) (:color |#a1a1aa)
                                      span
                                        {} $ :style $ {} (:white-space :nowrap) (:overflow :hidden) (:text-overflow :ellipsis)
                                        <> $ match
                                          find-collection all-cols $ :collection_id item
                                          (:some col) (:title col)
                                          (:none) (:collection_id item)
                                      span
                                        {} $ :style $ {} (:font-family "|ui-monospace, SFMono-Regular, Menlo, monospace") (:flex-shrink |0)
                                        <> $ :id item
                      span $ {}
          :schema $ quote $ Fn app.types/Store (List app.types/CardItem) (-> respo.schema/Element)
        'resolve-effective-news-date $ %{} 'CodeEntry
          :code $ quote $ defn resolve-effective-news-date (selected-date all-dates searching?)
            let
                latest-date $ .unwrap-or (first all-dates) |all
              cond
                  and searching? $ or (= selected-date |all) (= selected-date |latest)
                  , |all
                (= selected-date |all) |all
                (or (= selected-date |latest) (not (any? all-dates (fn (dk) (fn-type (Fn String (-> Bool))) (= dk selected-date)))))
                  , latest-date
                true selected-date
          :schema $ quote $ Fn String (List String) Bool (-> String)
        'root-cards-of $ %{} 'CodeEntry
          :code $ quote $ defn root-cards-of (scoped-cards)
            filter scoped-cards $ fn (c)
              fn-type $ Fn app.types/CardItem $ -> Bool
              let
                  pid $ :parent_id c
                or (.blank? pid)
                  match (find-card scoped-cards pid)
                    (:none) true
                    (:some _) false
          :schema $ quote $ Fn (List app.types/CardItem)
            -> $ List app.types/CardItem
        'shared-tag-count $ %{} 'CodeEntry
          :code $ quote $ defn shared-tag-count (tags-a tags-b)
            foldl tags-a 0 $ fn (acc ta)
              fn-type $ Fn Number String $ -> Number
              if (is-generic-tag? ta) acc $ let
                  tal $ ascii-lower $ .trim ta
                  hit? $ any? tags-b $ fn (tb)
                    fn-type $ Fn String $ -> Bool
                    =
                      ascii-lower $ .trim tb
                      , tal
                if hit? (+ acc 1) acc
          :schema $ quote $ Fn (List String) (List String) (-> Number)
        'short-chapter-label $ %{} 'CodeEntry
          :code $ quote $ defn short-chapter-label (title)
            -> title (.replace "| (1/2)" |) (.replace "| (1/3)" |) (.replace "| (1/4)" |) (.replace "| (1/5)" |) (.replace "| (1/6)" |) (.replace "| (1/7)" |) (.replace "| (1/8)" |)
          :schema $ quote $ Fn String (-> String)
        'tag-resonant-cards-of $ %{} 'CodeEntry
          :code $ quote $ defn tag-resonant-cards-of (all-cards card explicit-related)
            let
                cid $ :id card
                pid $ :parent_id card
                my-tags $ :tags card
                candidates $ filter all-cards $ fn (other)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  let
                      oid $ :id other
                      is-explicit? $ any? explicit-related $ fn (r)
                        fn-type $ Fn app.types/CardItem $ -> Bool
                        = (:id r) oid
                    and (not= oid cid) (not= oid pid)
                      not= (:parent_id other) cid
                      not is-explicit?
                      >
                        shared-tag-count my-tags $ :tags other
                        , 0
                sorted $ .sort candidates $ fn (a b)
                  fn-type $ Fn app.types/CardItem app.types/CardItem $ -> Number
                  let
                      sa $ shared-tag-count my-tags $ :tags a
                      sb $ shared-tag-count my-tags $ :tags b
                    if (not= sb sa) (- sb sa)
                      .compare (:date_key b) (:date_key a)
              slice sorted 0 $ Some $ if
                > (count sorted) 6
                , 6 (count sorted)
          :schema $ quote $ Fn (List app.types/CardItem) app.types/CardItem (List app.types/CardItem)
            -> $ List app.types/CardItem
        'top-news-tags $ %{} 'CodeEntry
          :code $ quote $ defn top-news-tags (items max-n)
            let
                uniq $ foldl items ([])
                  fn (acc item)
                    fn-type $ Fn (List String) app.types/CardItem $ -> (List String)
                    foldl (:tags item) acc $ fn (inner t)
                      fn-type $ Fn (List String) String $ -> (List String)
                      let
                          clean $ .trim t
                          tl $ ascii-lower clean
                          seen? $ any? inner $ fn (x)
                            fn-type $ Fn String $ -> Bool
                            = (ascii-lower x) tl
                        if
                          or (is-generic-tag? clean) seen?
                          , inner $ conj inner clean
                sorted $ .sort uniq $ fn (a b)
                  fn-type $ Fn String String $ -> Number
                  let
                      ca $ count-tag-occurrences items $ ascii-lower a
                      cb $ count-tag-occurrences items $ ascii-lower b
                    if (not= cb ca) (- cb ca) (.compare a b)
              slice sorted 0 $ Some $ if
                > (count sorted) max-n
                , max-n (count sorted)
          :schema $ quote $ Fn (List app.types/CardItem) Number
            -> $ List String
        'topic-group-title $ %{} 'CodeEntry
          :code $ quote $ defn topic-group-title (group-key)
            cond
                = group-key |pinned
                , "|置顶专题"
              (= group-key |mathematics) "|数学与形式化"
              (= group-key |physics) "|物理与科学哲学"
              (= group-key |programming-languages) "|编程语言与编译"
              (= group-key |web-and-graphics) "|现代前端与 Web"
              (= group-key |3d-graphics) "|实时 3D 与渲染"
              (= group-key |systems-and-ai) "|云原生与 AI 系统"
              (= group-key |interdisciplinary) "|跨学科与推演"
              (= group-key |visual-canvas) "|可视化与交互媒介"
              true group-key
          :schema $ quote $ Fn String (-> String)
        'trail-contains? $ %{} 'CodeEntry
          :code $ quote $ defn trail-contains? (trail cid)
            any? trail $ fn (item)
              fn-type $ Fn String $ -> Bool
              = item cid
          :schema $ quote $ Fn (List String) String (-> Bool)
        'truncate-preview $ %{} 'CodeEntry
          :code $ quote $ defn truncate-preview (raw max-len)
            let
                clean $ -> raw (.replace "|\n" "| ") (.replace |# |) (.replace |** |) (.replace "|`" |) (.trim)
              if
                > (count clean) max-len
                str
                  .slice clean 0 $ Some max-len
                  , "|…"
                , clean
          :schema $ quote $ Fn String Number (-> String)
        'unique-group-keys $ %{} 'CodeEntry
          :code $ quote $ defn unique-group-keys (cols)
            foldl cols ([])
              fn (acc col)
                fn-type $ Fn (List String) app.types/CollectionItem $ -> (List String)
                let
                    gk $ collection-group-key col
                    exists? $ any? acc $ fn (x)
                      fn-type $ Fn String $ -> Bool
                      = x gk
                  if exists? acc $ conj acc gk
          :schema $ quote $ Fn (List app.types/CollectionItem)
            -> $ List String
        'unique-sorted-dates $ %{} 'CodeEntry
          :code $ quote $ defn unique-sorted-dates (cards)
            let
                raw $ foldl cards ([])
                  fn (acc c)
                    fn-type $ Fn (List String) app.types/CardItem $ -> (List String)
                    let
                        dk $ .trim $ :date_key c
                        seen? $ any? acc $ fn (x)
                          fn-type $ Fn String $ -> Bool
                          = x dk
                      if
                        or (.blank? dk) seen?
                        , acc $ conj acc dk
              .sort raw $ fn (a b)
                fn-type $ Fn String String $ -> Number
                .compare b a
          :schema $ quote $ Fn (List app.types/CardItem)
            -> $ List String
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.comp.container $ :require
          respo.core :refer $ defcomp <> >> div span button input textarea img list-> create-element create-element-list
          reel.comp.reel :refer $ comp-typed-reel
          app.config :refer $ dev?
          app.style :as style
          app.api :as api
    'app.config $ %{} 'FileEntry
      :defs $ {} $ 'dev?
        %{} 'CodeEntry
          :code $ quote $ def dev?
            = |dev $
              get-env |mode
              , .unwrap-or |release
          :schema $ quote Bool
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.config
    'app.main $ %{} 'FileEntry
      :defs $ {}
        '*reel $ %{} 'CodeEntry
          :code $ quote $ defref *reel (typed/new-reel schema/store)
          :schema $ quote $ Ref (typed/State app.types/Op app.types/Store)
        'dispatch! $ %{} 'CodeEntry
          :code $ quote $ defn dispatch! (op)
            when
              and config/dev? $ match op
                (:states cursor data) false
                _ true
              js/console.log |Dispatch: op
            reset! *reel $ typed/record-op updater @*reel op (generate-id!) (shared/now-ms)
            when (should-sync-url-op? op)
              api/sync-url-hash! $ :store @*reel
            render-app!
            , &unit
          :schema $ quote $ Fn app.types/Op (-> Unit) (:features :io :js-ffi :state)
        'main! $ %{} 'CodeEntry
          :code $ quote $ defn main! ()
            println "|Running mode:" $ if config/dev? |dev |release
            if config/dev? $ calcit.js/load-console-formatter!
            render-app!
            api/refresh-workspace! dispatch! false
            api/subscribe-iframe-bridge! dispatch!
            api/subscribe-nav-and-shortcuts! dispatch!
            let
                get-store $ fn ()
                  fn-type $ Fn (-> app.types/Store) (:features :state)
                  :store @*reel
              api/subscribe-ui-context-capture! get-store dispatch!
            let
                is-auto? $ fn ()
                  fn-type $ Fn (-> Bool) (:features :state)
                  :auto-sync? $ :store @*reel
                get-rev $ fn ()
                  fn-type $ Fn (-> Number) (:features :state)
                  :revision $ :store @*reel
              api/subscribe-live-events! is-auto? get-rev dispatch!
              js/setInterval
                fn () $ when (is-auto?) (api/check-revision! get-rev dispatch!)
                , 2000
            listen-devtools-toggle! |k $ fn () $ on-control! (typed/Control :toggle)
            println "|Crawler Shell Knowledge Explorer started."
          :schema $ quote $ Fn (-> Unit) (:features :io :js-ffi :state)
        'mount-target $ %{} 'CodeEntry
          :code $ quote $ defn mount-target ()
            match (respo.ffi.browser/query-selector |.app)
              (:some el) el
              (:none) (raise "|mount target .app not found")
          :schema $ quote $ Fn (-> respo.dom/DomElement) (:features :js-ffi)
        'on-control! $ %{} 'CodeEntry
          :code $ quote $ defn on-control! (control)
            reset! *reel $ typed/apply-control updater @*reel control
            render-app!
            , &unit
          :schema $ quote $ Fn typed/Control (-> Unit) (:features :io :state)
        'reload! $ %{} 'CodeEntry
          :code $ quote $ defn reload! ()
            if (js-nullish? build-errors)
              do (clear-cache!)
                reset! *reel $ typed/refresh updater @*reel schema/store
                render-app!
                let
                    hud-ok! $ js-cast hud! $ Fn String String (-> Unit)
                  hud-ok! |ok~ |Ok
              let
                  hud-err! $ js-cast hud! $ Fn String (JsNullish JsObject) (-> Unit)
                hud-err! |error build-errors
            , &unit
          :schema $ quote $ Fn (-> Unit) (:features :io :js-ffi :state)
        'render-app! $ %{} 'CodeEntry
          :code $ quote $ defn render-app! ()
            render-with! (mount-target)
              fn () $ comp-container @*reel on-control!
              , dispatch!
          :schema $ quote $ Fn (-> Unit) (:features :io :state)
        'should-sync-url-op? $ %{} 'CodeEntry
          :code $ quote $ defn should-sync-url-op? (op)
            match op
              (:select-collection _) true
              (:navigate-card _) true
              (:open-pair _ _) true
              (:open-at-depth _ _) true
              (:close-from-depth _) true
              (:navigate-back) true
              (:apply-url-route _ _) true
              (:escape-ui) true
              _ false
          :schema $ quote $ Fn app.types/Op (-> Bool)
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.main $ :require
          respo.core :refer $ render-with! clear-cache!
          app.comp.container :refer $ comp-container
          app.updater :refer $ updater
          app.schema :as schema
          app.api :as api
          app.config :as config
          reel.util :refer $ listen-devtools-toggle!
          reel.typed :as typed
          js-ffi.shared :as shared
          |./calcit.build-errors :default build-errors
          |bottom-tip :default hud!
    'app.schema $ %{} 'FileEntry
      :defs $ {}
        'default-ai-target $ %{} 'CodeEntry
          :code $ quote $ def default-ai-target
            app.types/AiContextTarget :active? false :expanded? false :float-open? false :pos-x 24 :pos-y 24 :mode | :card-id | :zone |card :slide-idx -1 :slide-title | :start-sec -1 :selected-text | :user-note | :copied-tip |
          :schema $ quote app.types/AiContextTarget
        'default-card-form $ %{} 'CodeEntry
          :code $ quote $ def default-card-form
            app.types/NewCardForm :open? false :parent-id | :kind |note :title | :question | :content | :notes | :extra | :tags | :height-px 440
          :schema $ quote app.types/NewCardForm
        'default-col-form $ %{} 'CodeEntry
          :code $ quote $ def default-col-form
            app.types/NewCollectionForm :open? false :title | :topic |general :kind |topic :summary | :tags |
          :schema $ quote app.types/NewCollectionForm
        'empty-stats $ %{} 'CodeEntry
          :code $ quote $ def empty-stats
            app.types/StatsItem :total_collections 0 :news_channels 0 :total_cards 0 :news_items 0 :root_cards 0 :note_cards 0 :image_cards 0 :video_cards 0 :frame_cards 0 :link_cards 0 :deck_cards 0
          :schema $ quote app.types/StatsItem
        'store $ %{} 'CodeEntry
          :code $ quote $ def store
            app.types/Store :states ({}) :revision 0 :collections ([]) :cards ([]) :stats empty-stats :data-dir |.local-data :selected-collection |all :selected-domain |all :selected-news-date |latest :active-card-id None :pane-trail ([]) :nav-history ([]) :selected-kind |all :search-query | :layout-mode |tree :sidebar-open? true :sidebar-filter | :collapsed-groups ({}) :wide-panes ({}) :expanded-media ({}) :auto-sync? true :loading? false :notice | :focused-card-id None :frame-nonces ({}) :slide-indices ({}) :deck-modes ({}) :col-form default-col-form :card-form default-card-form :ai-target default-ai-target
          :schema $ quote app.types/Store
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.schema
    'app.style $ %{} 'FileEntry
      :defs $ {}
        'col-item $ %{} 'CodeEntry
          :code $ quote $ defstyle col-item
            {}
              |$0 $ {} (:height |30px) (:padding "|0 8px") (:border-radius |6px) (:cursor :pointer) (:transition "|background-color 100ms ease, color 100ms ease") (:display :flex) (:align-items :center) (:justify-content :space-between) (:gap |8px) (:color |#3f3f46)
              |$0:hover $ {} (:background-color |#f1f1f4) (:color |#18181b)
          :schema $ quote String
        'col-item-active $ %{} 'CodeEntry
          :code $ quote $ defstyle col-item-active
            {} $ |$0 $ {} (:background-color |#e4e4e7) (:color |#09090b)
          :schema $ quote String
        'dir-pane $ %{} 'CodeEntry
          :code $ quote $ defstyle dir-pane
            {} $ |$0 $ {} (:width "|clamp(248px, 22vw, 310px)") (:min-width "|clamp(248px, 22vw, 310px)") (:max-width "|clamp(248px, 22vw, 310px)") (:flex-shrink |0) (:height |100%) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:display :grid) (:grid-template-columns "|minmax(0, 1fr)") (:grid-template-rows "|auto minmax(0, 1fr)") (:overflow :hidden)
          :schema $ quote String
        'dir-row $ %{} 'CodeEntry
          :code $ quote $ defstyle dir-row
            {}
              |$0 $ {} (:padding "|10px 12px") (:border-radius |8px) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:cursor :pointer) (:display :grid) (:grid-template-rows "|auto auto") (:gap |4px)
                :transition "|background-color 120ms ease, border-color 120ms ease"
              |$0:hover $ {} (:background-color |#fafafa) (:border-color |#d4d4d8)
          :schema $ quote String
        'dir-row-active $ %{} 'CodeEntry
          :code $ quote $ defstyle dir-row-active
            {} $ |$0 $ {} (:background-color |#f4f4f5) (:border-color |#a1a1aa) (:box-shadow "|inset 2.5px 0 0 #27272a")
          :schema $ quote String
        'ghost-btn $ %{} 'CodeEntry
          :code $ quote $ defstyle ghost-btn
            {}
              |$0 $ {} (:height |24px) (:padding "|0 8px") (:border-radius |5px) (:border "|1px solid #e4e4e7") (:background-color |#fafafa) (:color |#52525b) (:font-size |11.5px) (:display :inline-flex) (:align-items :center) (:justify-content :center) (:white-space :nowrap) (:cursor :pointer)
                :transition "|background-color 120ms ease, color 120ms ease, border-color 120ms ease"
              |$0:hover $ {} (:background-color |#f1f1f4) (:border-color |#d4d4d8) (:color |#18181b)
          :schema $ quote String
        'gray-badge $ %{} 'CodeEntry
          :code $ quote $ defstyle gray-badge
            {} $ |$0 $ {} (:font-size |11px) (:font-weight |500) (:padding "|1px 7px") (:border-radius |4px) (:background-color |#f4f4f5) (:border "|1px solid #e4e4e7") (:color |#52525b) (:white-space :nowrap)
          :schema $ quote String
        'light-input $ %{} 'CodeEntry
          :code $ quote $ defstyle light-input
            {}
              |$0 $ {} (:height |30px) (:background-color |#ffffff) (:border "|1px solid #d4d4d8") (:border-radius |6px) (:color |#18181b) (:padding "|0 10px") (:font-size |12.5px) (:outline :none) (:transition "|border-color 120ms ease")
              |$0:focus $ {} $ :border-color |#71717a
          :schema $ quote String
        'main-area $ %{} 'CodeEntry
          :code $ quote $ defstyle main-area
            {} $ |$0 $ {} (:min-width |0) (:height |100vh) (:display :grid) (:grid-template-rows "|52px auto minmax(0, 1fr)") (:overflow :hidden) (:background-color |#f4f5f6)
          :schema $ quote String
        'media-fold-card $ %{} 'CodeEntry
          :code $ quote $ defstyle media-fold-card
            {} $ |$0 $ {} (:background-color |#fafafa) (:border "|1px solid #e4e4e7") (:border-radius |8px) (:overflow :hidden) (:display :flex) (:flex-direction :column)
          :schema $ quote String
        'modal-backdrop $ %{} 'CodeEntry
          :code $ quote $ defstyle modal-backdrop
            {} $ |$0 $ {} (:position :fixed) (:inset |0) (:background-color "|rgba(24, 24, 27, 0.35)") (:display :flex) (:align-items :center) (:justify-content :center) (:padding |24px) (:z-index |1000) (:animation "|calmFadeIn 140ms ease-out")
          :schema $ quote String
        'modal-panel $ %{} 'CodeEntry
          :code $ quote $ defstyle modal-panel
            {} $ |$0 $ {} (:width "|min(1200px, 94vw)") (:height |88vh) (:background-color |#ffffff) (:border "|1px solid #d4d4d8") (:border-radius |12px) (:display :grid) (:grid-template-rows "|48px minmax(0, 1fr)") (:overflow :hidden) (:box-shadow "|0 20px 48px rgba(24, 24, 27, 0.16)")
          :schema $ quote String
        'overview-card $ %{} 'CodeEntry
          :code $ quote $ defstyle overview-card
            {}
              |$0 $ {} (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:padding |16px) (:height |176px) (:display :grid) (:grid-template-rows "|22px auto 1fr 24px") (:gap |8px) (:cursor :pointer)
                :transition "|background-color 140ms ease, border-color 140ms ease, box-shadow 140ms ease"
              |$0:hover $ {} (:border-color |#a1a1aa) (:box-shadow "|0 2px 8px rgba(24, 24, 27, 0.04)")
          :schema $ quote String
        'overview-scroll $ %{} 'CodeEntry
          :code $ quote $ defstyle overview-scroll
            {} $ |$0 $ {} (:height |100%) (:overflow-y :auto) (:padding "|20px 24px 40px")
          :schema $ quote String
        'pane-scroll-body $ %{} 'CodeEntry
          :code $ quote $ defstyle pane-scroll-body
            {} $ |$0 $ {} (:overflow-y :auto) (:overflow-x :hidden) (:min-width |0) (:padding "|20px 24px 32px") (:display :flex) (:flex-direction :column) (:gap |16px)
          :schema $ quote String
        'panes-track $ %{} 'CodeEntry
          :code $ quote $ defstyle panes-track
            {} $ |$0 $ {} (:height |100%) (:display :flex) (:flex-direction :row) (:align-items :stretch) (:gap |16px) (:padding |16px) (:overflow-x :auto) (:overflow-y :hidden)
          :schema $ quote String
        'pill-btn $ %{} 'CodeEntry
          :code $ quote $ defstyle pill-btn
            {}
              |$0 $ {} (:height |28px) (:padding "|0 10px") (:border-radius |6px) (:border "|1px solid #d4d4d8") (:background-color |#ffffff) (:color |#3f3f46) (:font-size |12px) (:font-weight |500) (:display :inline-flex) (:align-items :center) (:justify-content :center) (:white-space :nowrap) (:cursor :pointer)
                :transition "|background-color 120ms ease, border-color 120ms ease, color 120ms ease"
              |$0:hover $ {} (:background-color |#f4f4f5) (:color |#18181b) (:border-color |#a1a1aa)
          :schema $ quote String
        'pill-btn-selected $ %{} 'CodeEntry
          :code $ quote $ defstyle pill-btn-selected
            {}
              |$0 $ {} (:background-color |#e4e4e7) (:border-color |#a1a1aa) (:color |#18181b)
              |$0:hover $ {} (:background-color |#d4d4d8) (:border-color |#71717a) (:color |#09090b)
          :schema $ quote String
        'primary-cta-btn $ %{} 'CodeEntry
          :code $ quote $ defstyle primary-cta-btn
            {}
              |$0 $ {} (:height |28px) (:padding "|0 12px") (:border-radius |6px) (:border "|1px solid #2563eb") (:background-color |#2563eb) (:color |#ffffff) (:font-size |12px) (:font-weight |500) (:display :inline-flex) (:align-items :center) (:justify-content :center) (:white-space :nowrap) (:cursor :pointer) (:transition "|background-color 120ms ease")
              |$0:hover $ {} (:background-color |#1d4ed8) (:border-color |#1d4ed8)
          :schema $ quote String
        'reading-pane $ %{} 'CodeEntry
          :code $ quote $ defstyle reading-pane
            {} $ |$0 $ {} (:width "|clamp(460px, 50vw, 680px)") (:min-width "|clamp(460px, 50vw, 680px)") (:max-width "|clamp(460px, 50vw, 680px)") (:flex-shrink |0) (:height |100%) (:background-color |#ffffff) (:border "|1px solid #e4e4e7") (:border-radius |10px) (:display :grid) (:grid-template-columns "|minmax(0, 1fr)") (:grid-template-rows "|auto minmax(0, 1fr) auto") (:overflow :hidden)
              :transition "|width 160ms ease, min-width 160ms ease, max-width 160ms ease"
          :schema $ quote String
        'reading-pane-wide $ %{} 'CodeEntry
          :code $ quote $ defstyle reading-pane-wide
            {} $ |$0 $ {} (:width "|clamp(620px, 68vw, 900px)") (:min-width "|clamp(620px, 68vw, 900px)") (:max-width "|clamp(620px, 68vw, 900px)")
          :schema $ quote String
        'shell-layout $ %{} 'CodeEntry
          :code $ quote $ defstyle shell-layout
            {} $ |$0 $ {} (:display :grid) (:grid-template-columns "|auto minmax(0, 1fr)") (:height |100vh) (:width |100vw) (:overflow :hidden) (:background-color |#f4f5f6) (:color |#27272a)
          :schema $ quote String
        'sidebar $ %{} 'CodeEntry
          :code $ quote $ defstyle sidebar
            {} $ |$0 $ {} (:width |272px) (:min-width |272px) (:max-width |272px) (:height |100vh) (:background-color |#fafafa) (:border-right "|1px solid #e4e4e7") (:display :flex) (:flex-direction :column) (:padding "|12px 12px") (:gap |8px) (:overflow-y :auto) (:overflow-x :hidden)
          :schema $ quote String
        'subdir-box $ %{} 'CodeEntry
          :code $ quote $ defstyle subdir-box
            {} $ |$0 $ {} (:background-color |#fafafa) (:border "|1px solid #e4e4e7") (:border-radius |8px) (:padding |12px) (:display :flex) (:flex-direction :column) (:gap |10px)
          :schema $ quote String
        'topbar $ %{} 'CodeEntry
          :code $ quote $ defstyle topbar
            {} $ |$0 $ {} (:height |52px) (:padding "|0 16px") (:border-bottom "|1px solid #e4e4e7") (:background-color |#ffffff) (:display :grid) (:grid-template-columns "|minmax(0, 1fr) auto") (:align-items :center) (:gap |16px) (:overflow :hidden)
          :schema $ quote String
        'tree-node $ %{} 'CodeEntry
          :code $ quote $ defstyle tree-node
            {}
              |$0 $ {} (:height |28px) (:padding "|0 8px") (:border-radius |6px) (:cursor :pointer) (:display :flex) (:align-items :center) (:justify-content :space-between) (:gap |6px) (:font-size |12.5px) (:color |#52525b) (:transition "|background-color 100ms ease, color 100ms ease")
              |$0:hover $ {} (:background-color |#f1f1f4) (:color |#18181b)
          :schema $ quote String
        'tree-node-active $ %{} 'CodeEntry
          :code $ quote $ defstyle tree-node-active
            {} $ |$0 $ {} (:background-color |#e4e4e7) (:color |#18181b)
          :schema $ quote String
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.style $ :require
          respo.css :refer $ defstyle
    'app.types $ %{} 'FileEntry
      :defs $ {}
        'AiContextTarget $ %{} 'CodeEntry
          :code $ quote $ defstruct AiContextTarget (:active? Bool) (:expanded? Bool) (:float-open? Bool) (:pos-x Number) (:pos-y Number) (:mode String) (:card-id String) (:zone String) (:slide-idx Number) (:slide-title String) (:start-sec Number) (:selected-text String) (:user-note String) (:copied-tip String)
          :schema $ quote StructDef
        'CardItem $ %{} 'CodeEntry
          :code $ quote $ defstruct CardItem (:id String) (:collection_id String) (:parent_id String)
            :related_ids $ List String
            :question String
            :notes String
            :sort_order Number
            :date_key String
            :source_url String
            :source_domain String
            :child_count Number
            :title String
            :source_agent String
            :tags $ List String
            :pinned Bool
            :kind String
            :markdown String
            :media_url String
            :poster_url String
            :caption String
            :alt_text String
            :frame_url String
            :height_px Number
            :summary String
            :link_url String
            :domain String
            :excerpt String
            :slides $ List app.types/SlideItem
            :created_at_ms Number
            :updated_at_ms Number
          :schema $ quote StructDef
        'CollectionItem $ %{} 'CodeEntry
          :code $ quote $ defstruct CollectionItem (:id String) (:title String) (:summary String) (:topic String) (:kind String)
            :tags $ List String
            :status String
            :card_count Number
            :root_count Number
            :created_at_ms Number
            :updated_at_ms Number
          :schema $ quote StructDef
        'CreateCardWire $ %{} 'CodeEntry
          :code $ quote $ defstruct CreateCardWire (:collection_id String)
            :parent_id $ Option String
            :question $ Option String
            :notes $ Option String
            :title String
            :source_agent String
            :tags $ List String
            :pinned Bool
            :kind String
            :markdown $ Option String
            :inline_html $ Option String
            :height_px $ Option Number
            :summary $ Option String
            :link_url $ Option String
            :excerpt $ Option String
          :schema $ quote StructDef
        'CreateCollectionWire $ %{} 'CodeEntry
          :code $ quote $ defstruct CreateCollectionWire (:title String) (:topic String) (:kind String) (:summary String)
            :tags $ List String
            :status String
          :schema $ quote StructDef
        'CursorKey $ %{} 'CodeEntry
          :code $ quote $ defunion CursorKey Tag String Number
          :schema $ quote UnionDef
        'NewCardForm $ %{} 'CodeEntry
          :code $ quote $ defstruct NewCardForm (:open? Bool) (:parent-id String) (:kind String) (:title String) (:question String) (:content String) (:notes String) (:extra String) (:tags String) (:height-px Number)
          :schema $ quote StructDef
        'NewCollectionForm $ %{} 'CodeEntry
          :code $ quote $ defstruct NewCollectionForm (:open? Bool) (:title String) (:topic String) (:kind String) (:summary String) (:tags String)
          :schema $ quote StructDef
        'Op $ %{} 'CodeEntry
          :code $ quote $ defenum Op
            :states (List app.types/CursorKey) app.types/StateValue
            :set-loading Bool
            :set-notice String
            :apply-workspace app.types/WorkspacePayload
            :select-collection String
            :select-domain String
            :select-news-date String
            :select-news-day String
            :navigate-card $ Option String
            :open-pair String String
            :navigate-back
            :open-at-depth Number String
            :close-from-depth Number
            :toggle-wide-pane String
            :toggle-media-expanded String
            :set-media-expanded String Bool
            :toggle-sidebar
            :set-sidebar-filter String
            :toggle-topic-group String
            :set-topic-group-collapsed String Bool
            :select-kind String
            :set-search String
            :set-layout String
            :toggle-auto-sync
            :focus-card $ Option String
            :bump-frame-nonce String
            :set-slide-index String Number
            :set-deck-mode String String
            :toggle-col-form Bool
            :edit-col-form String String
            :reset-col-form
            :toggle-card-form Bool
            :open-child-card-form String
            :edit-card-form String String
            :set-card-height Number
            :reset-card-form
            :set-ai-target app.types/AiContextTarget
            :hide-ai-float
            :toggle-ai-dock Bool
            :edit-ai-note String
            :set-ai-copied-tip String
            :clear-ai-target
            :apply-url-route String $ List String
            :escape-ui
          :schema $ quote EnumDef
        'PinWire $ %{} 'CodeEntry
          :code $ quote $ defstruct PinWire (:pinned Bool)
          :schema $ quote StructDef
        'RevisionWire $ %{} 'CodeEntry
          :code $ quote $ defstruct RevisionWire (:revision Number)
          :schema $ quote StructDef
        'SetFocusWire $ %{} 'CodeEntry
          :code $ quote $ defstruct SetFocusWire (:mode String) (:collection_id String) (:collection_title String) (:card_id String) (:card_kind String) (:card_title String) (:zone String) (:slide_index Number) (:slide_title String) (:start_sec Number) (:selected_text String) (:user_note String)
          :schema $ quote StructDef
        'SlideItem $ %{} 'CodeEntry
          :code $ quote $ defstruct SlideItem (:title String) (:subtitle String)
            :bullets $ List String
            :callout String
            :narration String
            :image_url String
            :has_start_sec Bool
            :start_sec Number
          :schema $ quote StructDef
        'StateValue $ %{} 'CodeEntry
          :code $ quote $ defunion StateValue Bool Number String Tag (Option app.types/StateValue) (List app.types/StateValue) (Map app.types/CursorKey app.types/StateValue)
          :schema $ quote UnionDef
        'StatsItem $ %{} 'CodeEntry
          :code $ quote $ defstruct StatsItem (:total_collections Number) (:news_channels Number) (:total_cards Number) (:news_items Number) (:root_cards Number) (:note_cards Number) (:image_cards Number) (:video_cards Number) (:frame_cards Number) (:link_cards Number) (:deck_cards Number)
          :schema $ quote StructDef
        'StatusWire $ %{} 'CodeEntry
          :code $ quote $ defstruct StatusWire (:status String)
          :schema $ quote StructDef
        'Store $ %{} 'CodeEntry
          :code $ quote $ defstruct Store
            :states $ Map app.types/CursorKey app.types/StateValue
            :revision Number
            :collections $ List app.types/CollectionItem
            :cards $ List app.types/CardItem
            :stats app.types/StatsItem
            :data-dir String
            :selected-collection String
            :selected-domain String
            :selected-news-date String
            :active-card-id $ Option String
            :pane-trail $ List String
            :nav-history $ List String
            :selected-kind String
            :search-query String
            :layout-mode String
            :sidebar-open? Bool
            :sidebar-filter String
            :collapsed-groups $ Map String Bool
            :wide-panes $ Map String Bool
            :expanded-media $ Map String Bool
            :auto-sync? Bool
            :loading? Bool
            :notice String
            :focused-card-id $ Option String
            :frame-nonces $ Map String Number
            :slide-indices $ Map String Number
            :deck-modes $ Map String String
            :col-form app.types/NewCollectionForm
            :card-form app.types/NewCardForm
            :ai-target app.types/AiContextTarget
          :schema $ quote StructDef
        'TreeFlatEntry $ %{} 'CodeEntry
          :code $ quote $ defstruct TreeFlatEntry (:card app.types/CardItem) (:depth Number)
          :schema $ quote StructDef
        'WorkspacePayload $ %{} 'CodeEntry
          :code $ quote $ defstruct WorkspacePayload (:revision Number)
            :collections $ List app.types/CollectionItem
            :cards $ List app.types/CardItem
            :stats app.types/StatsItem
            :data_dir String
          :schema $ quote StructDef
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.types
    'app.updater $ %{} 'FileEntry
      :defs $ {}
        'build-ancestor-trail $ %{} 'CodeEntry
          :code $ quote $ defn build-ancestor-trail (cards cid depth)
            if (>= depth 32) ([] cid)
              match (lookup-card cards cid)
                (:none) ([] cid)
                (:some card)
                  let
                      pid $ :parent_id card
                    if
                      or (.blank? pid) (= pid cid)
                      [] cid
                      match (lookup-card cards pid)
                        (:none) ([] cid)
                        (:some _)
                          conj
                            build-ancestor-trail cards pid $ + depth 1
                            , cid
          :schema $ quote $ Fn (List app.types/CardItem) String Number
            -> $ List String
        'first-root-card-id $ %{} 'CodeEntry
          :code $ quote $ defn first-root-card-id (cards col-id)
            let
                scoped $ filter cards $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  = (:collection_id c) col-id
                roots $ filter scoped $ fn (c)
                  fn-type $ Fn app.types/CardItem $ -> Bool
                  let
                      pid $ :parent_id c
                    or (.blank? pid)
                      match (lookup-card scoped pid)
                        (:none) true
                        (:some _) false
              match (first roots)
                (:some r)
                  Some $ :id r
                (:none) None
          :schema $ quote $ Fn (List app.types/CardItem) String
            -> $ Option String
        'index-of-id $ %{} 'CodeEntry
          :code $ quote $ defn index-of-id (items target idx)
            match (nth items idx)
              (:none) -1
              (:some item)
                if (= item target) idx $ index-of-id items target $ + idx 1
          :schema $ quote $ Fn (List String) String Number (-> Number)
        'lookup-card $ %{} 'CodeEntry
          :code $ quote $ defn lookup-card (cards cid)
            find cards $ fn (c)
              fn-type $ Fn app.types/CardItem $ -> Bool
              = (:id c) cid
          :schema $ quote $ Fn (List app.types/CardItem) String
            -> $ Option app.types/CardItem
        'lookup-collection $ %{} 'CodeEntry
          :code $ quote $ defn lookup-collection (cols cid)
            find cols $ fn (c)
              fn-type $ Fn app.types/CollectionItem $ -> Bool
              = (:id c) cid
          :schema $ quote $ Fn (List app.types/CollectionItem) String
            -> $ Option app.types/CollectionItem
        'updater $ %{} 'CodeEntry
          :code $ quote $ defn updater (store op op-id op-time)
            match op
              (:states cursor data)
                assoc store :states $ decode-map-as
                  respo.cursor/update-state-tree (:states store) cursor data
                  Map app.types/CursorKey app.types/StateValue
              (:set-loading loading?) (assoc store :loading? loading?)
              (:set-notice msg) (assoc store :notice msg)
              (:apply-workspace payload)
                let
                    cols $ :collections payload
                    cards $ :cards payload
                    cur-col $ :selected-collection store
                    col-exists? $ any? cols $ fn (c)
                      fn-type $ Fn app.types/CollectionItem $ -> Bool
                      = (:id c) cur-col
                    next-col $ if
                      or (= cur-col |all) (= cur-col |news-hub) col-exists?
                      , cur-col |all
                    valid-trail $ filter (:pane-trail store)
                      fn (cid)
                        fn-type $ Fn String $ -> Bool
                        match (lookup-card cards cid)
                          (:some _) true
                          (:none) false
                    valid-active $ if (empty? valid-trail) None $ last valid-trail
                  -> store
                    assoc :revision $ :revision payload
                    assoc :collections cols
                    assoc :cards cards
                    assoc :stats $ :stats payload
                    assoc :data-dir $ :data_dir payload
                    assoc :selected-collection next-col
                    assoc :pane-trail valid-trail
                    assoc :active-card-id valid-active
                    assoc :loading? false
              (:select-collection cid)
                if
                  or (= cid |all) (= cid |news-hub)
                  -> store (assoc :selected-collection cid) (assoc :selected-news-date |latest) (assoc :active-card-id None)
                    assoc :pane-trail $ []
                    assoc :nav-history $ []
                    assoc :layout-mode |tree
                  let
                      is-news-col? $ match
                        lookup-collection (:collections store) cid
                        (:some col)
                          = (:kind col) |news
                        (:none) false
                      root-opt $ if is-news-col? None $ first-root-card-id (:cards store) cid
                      init-trail $ match root-opt
                        (:some rid) ([] rid)
                        (:none) ([])
                    -> store (assoc :selected-collection cid) (assoc :selected-news-date |latest) (assoc :active-card-id root-opt) (assoc :pane-trail init-trail)
                      assoc :nav-history $ []
                      assoc :layout-mode |tree
              (:select-domain dom) (assoc store :selected-domain dom)
              (:select-news-date dk) (assoc store :selected-news-date dk)
              (:select-news-day dk)
                -> store (assoc :selected-collection |news-hub) (assoc :selected-news-date dk) (assoc :active-card-id None)
                  assoc :pane-trail $ []
                  assoc :nav-history $ []
                  assoc :layout-mode |tree
              (:open-pair first-id second-id)
                let
                    next-col $ match
                      lookup-card (:cards store) first-id
                      (:some c) (:collection_id c)
                      (:none) (:selected-collection store)
                  -> store (assoc :selected-collection next-col)
                    assoc :pane-trail $ [] first-id second-id
                    assoc :active-card-id $ Some second-id
                    assoc :layout-mode |tree
              (:navigate-card target-opt)
                match target-opt
                  (:none)
                    -> store (assoc :active-card-id None)
                      assoc :pane-trail $ []
                  (:some target-id)
                    let
                        prev-history $ match (:active-card-id store)
                          (:none) (:nav-history store)
                          (:some prev-id)
                            if (= prev-id target-id) (:nav-history store)
                              conj (:nav-history store) prev-id
                        next-col $ match
                          lookup-card (:cards store) target-id
                          (:some target-card) (:collection_id target-card)
                          (:none) (:selected-collection store)
                        next-trail $ build-ancestor-trail (:cards store) target-id 0
                      -> store (assoc :selected-collection next-col)
                        assoc :active-card-id $ Some target-id
                        assoc :pane-trail next-trail
                        assoc :nav-history prev-history
                        assoc :layout-mode |tree
              (:open-at-depth depth target-id)
                let
                    cur-trail $ :pane-trail store
                    safe-d $ if (< depth 0) 0 $ if
                      > depth $ count cur-trail
                      count cur-trail
                      , depth
                    prefix $ slice cur-trail 0 $ Some safe-d
                    existing-i $ index-of-id prefix target-id 0
                    next-trail $ if (>= existing-i 0)
                      slice prefix 0 $ Some $ + existing-i 1
                      conj prefix target-id
                    prev-history $ match (:active-card-id store)
                      (:none) (:nav-history store)
                      (:some prev-id)
                        if (= prev-id target-id) (:nav-history store)
                          conj (:nav-history store) prev-id
                  -> store (assoc :pane-trail next-trail)
                    assoc :active-card-id $ Some target-id
                    assoc :nav-history prev-history
                    assoc :layout-mode |tree
              (:close-from-depth idx)
                let
                    cur-trail $ :pane-trail store
                    safe-i $ if (< idx 0) 0 $ if
                      > idx $ count cur-trail
                      count cur-trail
                      , idx
                    next-trail $ slice cur-trail 0 $ Some safe-i
                    next-active $ if (empty? next-trail) None $ last next-trail
                  -> store (assoc :pane-trail next-trail) (assoc :active-card-id next-active)
              (:navigate-back)
                let
                    cur-trail $ :pane-trail store
                  if
                    > (count cur-trail) 1
                    let
                        shrunk-trail $ butlast cur-trail
                      -> store (assoc :pane-trail shrunk-trail)
                        assoc :active-card-id $ last shrunk-trail
                    if
                      = (count cur-trail) 1
                      -> store
                        assoc :pane-trail $ []
                        assoc :active-card-id None
                      , store
              (:toggle-wide-pane cid)
                let
                    m $ :wide-panes store
                    cur $ .unwrap-or (get m cid) false
                  assoc store :wide-panes $ assoc m cid $ not cur
              (:toggle-media-expanded k)
                let
                    m $ :expanded-media store
                    cur $ .unwrap-or (get m k) false
                  assoc store :expanded-media $ assoc m k $ not cur
              (:set-media-expanded k val)
                assoc store :expanded-media $ assoc (:expanded-media store) k val
              (:toggle-sidebar)
                assoc store :sidebar-open? $ not $ :sidebar-open? store
              (:set-sidebar-filter q) (assoc store :sidebar-filter q)
              (:toggle-topic-group g)
                let
                    m $ :collapsed-groups store
                    cur $ .unwrap-or (get m g) false
                  assoc store :collapsed-groups $ assoc m g $ not cur
              (:set-topic-group-collapsed g collapsed?)
                assoc store :collapsed-groups $ assoc (:collapsed-groups store) g collapsed?
              (:select-kind kind) (assoc store :selected-kind kind)
              (:set-search q) (assoc store :search-query q)
              (:set-layout mode) (assoc store :layout-mode mode)
              (:toggle-auto-sync)
                assoc store :auto-sync? $ not $ :auto-sync? store
              (:focus-card card-opt) (assoc store :focused-card-id card-opt)
              (:bump-frame-nonce card-id)
                let
                    nonces $ :frame-nonces store
                    prev $ .unwrap-or (get nonces card-id) 0
                  assoc store :frame-nonces $ assoc nonces card-id $ + prev 1
              (:set-slide-index card-id idx)
                assoc store :slide-indices $ assoc (:slide-indices store) card-id idx
              (:set-deck-mode card-id mode)
                assoc store :deck-modes $ assoc (:deck-modes store) card-id mode
              (:toggle-col-form open?)
                assoc store :col-form $ assoc (:col-form store) :open? open?
              (:edit-col-form field val)
                let
                    f $ :col-form store
                    next-f $ cond
                        = field |title
                        assoc f :title val
                      (= field |topic) (assoc f :topic val)
                      (= field |kind) (assoc f :kind val)
                      (= field |summary) (assoc f :summary val)
                      (= field |tags) (assoc f :tags val)
                      true f
                  assoc store :col-form next-f
              (:reset-col-form) (assoc store :col-form schema/default-col-form)
              (:toggle-card-form open?)
                assoc store :card-form $ assoc (:card-form store) :open? open?
              (:open-child-card-form parent-id)
                assoc store :card-form $ -> schema/default-card-form (assoc :open? true) (assoc :parent-id parent-id)
              (:edit-card-form field val)
                let
                    f $ :card-form store
                    next-f $ cond
                        = field |parent-id
                        assoc f :parent-id val
                      (= field |kind) (assoc f :kind val)
                      (= field |title) (assoc f :title val)
                      (= field |question) (assoc f :question val)
                      (= field |content) (assoc f :content val)
                      (= field |notes) (assoc f :notes val)
                      (= field |extra) (assoc f :extra val)
                      (= field |tags) (assoc f :tags val)
                      true f
                  assoc store :card-form next-f
              (:set-card-height h)
                assoc store :card-form $ assoc (:card-form store) :height-px h
              (:reset-card-form) (assoc store :card-form schema/default-card-form)
              (:set-ai-target target)
                let
                    prev-note $ :user-note $ :ai-target store
                    eff-note $ if
                      .blank? $ :user-note target
                      , prev-note $ :user-note target
                  assoc store :ai-target $ assoc target :user-note eff-note
              (:hide-ai-float)
                assoc store :ai-target $ assoc (:ai-target store) :float-open? false
              (:toggle-ai-dock open?)
                assoc store :ai-target $ assoc (:ai-target store) :expanded? open?
              (:edit-ai-note note)
                assoc store :ai-target $ assoc (:ai-target store) :user-note note
              (:set-ai-copied-tip tip)
                assoc store :ai-target $ assoc (:ai-target store) :copied-tip tip
              (:clear-ai-target) (assoc store :ai-target schema/default-ai-target)
              (:apply-url-route route-col route-trail)
                let
                    cols $ :collections store
                    cards $ :cards store
                    valid-trail $ filter route-trail $ fn (cid)
                      fn-type $ Fn String $ -> Bool
                      match (lookup-card cards cid)
                        (:some _) true
                        (:none) false
                    col-known? $ or (= route-col |all) (= route-col |news-hub)
                      any? cols $ fn (c)
                        fn-type $ Fn app.types/CollectionItem $ -> Bool
                        = (:id c) route-col
                  if
                    not $ empty? valid-trail
                    let
                        first-id $ .unwrap-or (first valid-trail) |
                        expanded-trail $ if
                          and (.blank? route-col)
                            = (count valid-trail) 1
                          build-ancestor-trail cards first-id 0
                          , valid-trail
                        eff-col $ if col-known? route-col $ match (lookup-card cards first-id)
                          (:some fc) (:collection_id fc)
                          (:none) (:selected-collection store)
                      -> store (assoc :selected-collection eff-col) (assoc :pane-trail expanded-trail)
                        assoc :active-card-id $ last expanded-trail
                        assoc :layout-mode |tree
                    if col-known?
                      if
                        or (= route-col |all) (= route-col |news-hub)
                        -> store (assoc :selected-collection route-col) (assoc :selected-news-date |latest) (assoc :active-card-id None)
                          assoc :pane-trail $ []
                          assoc :layout-mode |tree
                        let
                            is-news-col? $ match (lookup-collection cols route-col)
                              (:some col)
                                = (:kind col) |news
                              (:none) false
                            root-opt $ if is-news-col? None $ first-root-card-id cards route-col
                            init-trail $ match root-opt
                              (:some rid) ([] rid)
                              (:none) ([])
                          -> store (assoc :selected-collection route-col) (assoc :selected-news-date |latest) (assoc :active-card-id root-opt) (assoc :pane-trail init-trail) (assoc :layout-mode |tree)
                      , store
              (:escape-ui)
                match (:focused-card-id store)
                  (:some _) (assoc store :focused-card-id None)
                  (:none)
                    if
                      :float-open? $ :ai-target store
                      assoc store :ai-target $ assoc (:ai-target store) :float-open? false
                      if
                        :open? $ :card-form store
                        assoc store :card-form $ assoc (:card-form store) :open? false
                        if
                          :open? $ :col-form store
                          assoc store :col-form $ assoc (:col-form store) :open? false
                          let
                              cur-trail $ :pane-trail store
                            if
                              > (count cur-trail) 1
                              let
                                  shrunk-trail $ butlast cur-trail
                                -> store (assoc :pane-trail shrunk-trail)
                                  assoc :active-card-id $ last shrunk-trail
                              if
                                = (count cur-trail) 1
                                -> store
                                  assoc :pane-trail $ []
                                  assoc :active-card-id None
                                if
                                  not $ .blank? $ :search-query store
                                  assoc store :search-query |
                                  , store
          :schema $ quote $ Fn app.types/Store app.types/Op String Number (-> app.types/Store)
          :tests $ [] $ %{} 'TestEntry (:name |navigates-panes-and-tracks-ai-target)
            :code $ quote $ let
                s0 schema/store
                s1 $ updater s0 (app.types/Op :open-at-depth 0 |c-l1) |t1 1
                s2 $ updater s1 (app.types/Op :open-at-depth 1 |c-l2) |t2 2
                s3 $ updater s2 (app.types/Op :open-at-depth 2 |c-l3) |t3 3
                s4 $ updater s3 (app.types/Op :open-at-depth 1 |c-l2-alt) |t4 4
                s5 $ updater s4 (app.types/Op :close-from-depth 1) |t5 5
                target $ app.types/AiContextTarget :active? true :expanded? true :float-open? true :pos-x 100 :pos-y 120 :mode |selection :card-id |demo-lecture-card :zone |slide :slide-idx 4 :slide-title "|Section 2" :start-sec 146.5 :selected-text "|sample highlighted excerpt" :user-note | :copied-tip |
                s6 $ updater s5 (app.types/Op :set-ai-target target) |t6 6
                s7 $ updater s6 (app.types/Op :edit-ai-note "|做成交互演示") |t7 7
                s8 $ updater s7 (app.types/Op :select-domain |mathematics) |t8 8
                s9 $ updater s8 (app.types/Op :set-topic-group-collapsed |physics true) |t9 9
                s10 $ updater s9 (app.types/Op :open-pair |news-item-1 |news-point-1) |t10 10
                s11 $ updater
                  assoc s10 :focused-card-id $ Some |news-point-1
                  app.types/Op :escape-ui
                  , |t11 11
                s11b $ updater s11 (app.types/Op :hide-ai-float) |t11b 11
                s12 $ updater s11b (app.types/Op :escape-ui) |t12 12
                s13 $ updater s12
                  app.types/Op :apply-url-route |news-hub $ []
                  , |t13 13
              assert=
                count $ :pane-trail s3
                , 3
              assert= (:pane-trail s4) ([] |c-l1 |c-l2-alt)
              assert= (:pane-trail s5) ([] |c-l1)
              assert=
                :card-id $ :ai-target s6
                , |demo-lecture-card
              assert=
                :user-note $ :ai-target s7
                , "|做成交互演示"
              assert= (:selected-domain s8) |mathematics
              assert=
                .unwrap-or
                  get (:collapsed-groups s9) |physics
                  , false
                , true
              assert= (:pane-trail s10) ([] |news-item-1 |news-point-1)
              assert= (:focused-card-id s11) None
              assert= (:pane-trail s12) ([] |news-item-1)
              assert= (:selected-collection s13) |news-hub
      :ns $ %{} 'NsEntry $ :code
        quote $ ns app.updater $ :require (app.schema :as schema)
