const state = {
  problems: [],
  currentProblemId: 1,
  editorFontSize: 16,
  packageName: "总题库 23 题",
  history: [],
  completionIndex: 0,
  completionItems: [],
  submitSeq: 0,
  isSubmitting: false,
  libraryState: null,
  collapsedFolderIds: [],
  pendingProblemAction: null,
};

const STORAGE_KEYS = { history: "oj_submission_history_v6", collapsedFolders: "oj_library_collapsed_v1" };

const LANGUAGE_PROFILES = {
  c: {
    keywords: ["if","else","for","while","return","int","long","double","float","char","bool","void","struct","typedef","switch","case","break","continue","const","static","sizeof","include"],
    types: ["printf","scanf","malloc","free"],
    builtins: ["stdin","stdout"]
  },
  cpp: {
    keywords: ["if","else","for","while","return","int","long","double","float","char","bool","void","class","struct","public","private","protected","template","typename","using","namespace","switch","case","break","continue","const","auto","static","new","delete","include"],
    types: ["vector","string","map","set","queue","stack","deque","pair","unordered_map","unordered_set"],
    builtins: ["cin","cout","endl","sort","lower_bound","upper_bound","begin","end","ios","tie"]
  },
  java: {
    keywords: ["public","class","static","void","int","long","double","float","char","boolean","if","else","for","while","return","new","import","package","try","catch","finally"],
    types: ["String","ArrayList","HashMap","HashSet","Scanner","BufferedReader"],
    builtins: ["System","out","println","print"]
  },
  python: {
    keywords: ["def","if","elif","else","for","while","return","import","from","as","try","except","finally","class","in","not","and","or","True","False","None"],
    types: ["list","dict","set","tuple","str","int","float"],
    builtins: ["print","input","range","len","enumerate","map","filter","sorted"]
  }
};

const LANGUAGE_COMPLETIONS = {
  c: [
    { label: "include", insert: "#include <stdio.h>" },
    { label: "stdio", insert: "#include <stdio.h>" },
    { label: "for", insert: "for (int i = 0; i < n; ++i) {\n    \n}" },
    { label: "while", insert: "while () {\n    \n}" },
    { label: "if", insert: "if () {\n    \n}" },
    { label: "printf", insert: "printf(\"%d\\n\", x);" },
    { label: "scanf", insert: "scanf(\"%d\", &x);" },
    { label: "main", insert: "int main() {\n    \n    return 0;\n}" }
  ],
  cpp: [
    { label: "include", insert: "#include <iostream>" },
    { label: "iostream", insert: "#include <iostream>" },
    { label: "vector", insert: "vector<int> v;" },
    { label: "string", insert: "string s;" },
    { label: "algorithm", insert: "#include <algorithm>" },
    { label: "sort", insert: "sort(v.begin(), v.end());" },
    { label: "lower_bound", insert: "lower_bound(v.begin(), v.end(), x)" },
    { label: "upper_bound", insert: "upper_bound(v.begin(), v.end(), x)" },
    { label: "cin", insert: "cin >> " },
    { label: "cout", insert: "cout << " },
    { label: "for", insert: "for (int i = 0; i < n; ++i) {\n    \n}" },
    { label: "while", insert: "while () {\n    \n}" },
    { label: "if", insert: "if () {\n    \n}" },
    { label: "else", insert: "else {\n    \n}" },
    { label: "main", insert: "int main() {\n    ios::sync_with_stdio(false);\n    cin.tie(nullptr);\n\n    \n\n    return 0;\n}" },
    { label: "ios", insert: "ios::sync_with_stdio(false);" },
    { label: "tie", insert: "cin.tie(nullptr);" },
    { label: "using", insert: "using namespace std;" },
    { label: "return", insert: "return 0;" }
  ],
  java: [
    { label: "class", insert: "public class Main {\n    public static void main(String[] args) {\n        \n    }\n}" },
    { label: "main", insert: "public static void main(String[] args) {\n    \n}" },
    { label: "scanner", insert: "Scanner sc = new Scanner(System.in);" },
    { label: "system", insert: "System.out.println();" },
    { label: "for", insert: "for (int i = 0; i < n; i++) {\n    \n}" },
    { label: "while", insert: "while () {\n    \n}" },
    { label: "if", insert: "if () {\n    \n}" }
  ],
  python: [
    { label: "def", insert: "def solve():\n    pass\n" },
    { label: "if", insert: "if __name__ == '__main__':\n    solve()\n" },
    { label: "for", insert: "for i in range(n):\n    pass\n" },
    { label: "while", insert: "while True:\n    break\n" },
    { label: "print", insert: "print()" },
    { label: "input", insert: "input()" },
    { label: "list", insert: "list(map(int, input().split()))" }
  ]
};

const INDENT_UNIT = "    ";
const AUTO_PAIR_MAP = { "(": ")", "[": "]", "{": "}", '"': '"', "'": "'" };
const CLOSING_PAIR_SET = new Set(Object.values(AUTO_PAIR_MAP));

const els = {
  problemPickerButton: document.getElementById("problemPickerButton"),
  problemPickerMenu: document.getElementById("problemPickerMenu"),
  importFolderButton: document.getElementById("importFolderButton"),
  libraryManagerButton: document.getElementById("libraryManagerButton"),
  folderInput: document.getElementById("folderInput"),
  prevProblemButton: document.getElementById("prevProblemButton"),
  nextProblemButton: document.getElementById("nextProblemButton"),
  languageSelect: document.getElementById("languageSelect"),
  saveState: document.getElementById("saveState"),
  problemTitle: document.getElementById("problemTitle"),
  problemScore: document.getElementById("problemScore"),
  problemTimeLimit: document.getElementById("problemTimeLimit"),
  problemMemoryLimit: document.getElementById("problemMemoryLimit"),
  problemTags: document.getElementById("problemTags"),
  problemDescription: document.getElementById("problemDescription"),
  problemImageBlock: document.getElementById("problemImageBlock"),
  problemImageList: document.getElementById("problemImageList"),
  problemInputFormat: document.getElementById("problemInputFormat"),
  problemOutputFormat: document.getElementById("problemOutputFormat"),
  problemNotes: document.getElementById("problemNotes"),
  problemNotesBlock: document.getElementById("problemNotesBlock"),
  problemDataList: document.getElementById("problemDataList"),
  problemRestrictionList: document.getElementById("problemRestrictionList"),
  sampleList: document.getElementById("sampleList"),
  codeEditor: document.getElementById("codeEditor"),
  highlightLayer: document.getElementById("highlightLayer"),
  lineNumbers: document.getElementById("lineNumbers"),
  submitButton: document.getElementById("submitButton"),
  submitButtonText: document.getElementById("submitButtonText"),
  submitSpinner: document.getElementById("submitSpinner"),
  consolePanel: document.getElementById("consolePanel"),
  consoleGrip: document.getElementById("consoleGrip"),
  closeConsoleButton: document.getElementById("closeConsoleButton"),
  resultCard: document.getElementById("resultCard"),
  lastSubmitTime: document.getElementById("lastSubmitTime"),
  scoreText: document.getElementById("scoreText"),
  resultHeadline: document.getElementById("resultHeadline"),
  compilerOutput: document.getElementById("compilerOutput"),
  statMemory: document.getElementById("statMemory"),
  statCpu: document.getElementById("statCpu"),
  statWall: document.getElementById("statWall"),
  judgeTable: document.getElementById("judgeTable"),
  judgeTableBody: document.getElementById("judgeTableBody"),
  fontSizeSelect: document.getElementById("fontSizeSelect"),
  splitter: document.getElementById("splitter"),
  workspace: document.getElementById("workspace"),
  problemPanel: document.getElementById("problemPanel"),
  editorPanel: document.getElementById("editorPanel"),
  mobileTabs: [...document.querySelectorAll(".mobile-tab")],
  historyList: document.getElementById("historyList"),
  clearHistoryButton: document.getElementById("clearHistoryButton"),
  completionBox: document.getElementById("completionBox"),
  completionList: document.getElementById("completionList"),
  importModal: document.getElementById("importModal"),
  closeImportModalButton: document.getElementById("closeImportModalButton"),
  importFolderNameInput: document.getElementById("importFolderNameInput"),
  importTargetFolderSelect: document.getElementById("importTargetFolderSelect"),
  importFolderHint: document.getElementById("importFolderHint"),
  pickPackageFolderButton: document.getElementById("pickPackageFolderButton"),
  selectAddedProblemsCheckbox: document.getElementById("selectAddedProblemsCheckbox"),
  importStatusText: document.getElementById("importStatusText"),
  submitPackageImportButton: document.getElementById("submitPackageImportButton"),
  libraryModal: document.getElementById("libraryModal"),
  closeLibraryModalButton: document.getElementById("closeLibraryModalButton"),
  newLibraryFolderInput: document.getElementById("newLibraryFolderInput"),
  createLibraryFolderButton: document.getElementById("createLibraryFolderButton"),
  refreshLibraryButton: document.getElementById("refreshLibraryButton"),
  libraryTree: document.getElementById("libraryTree"),
  libraryStatusText: document.getElementById("libraryStatusText"),
  librarySelectionSummary: document.getElementById("librarySelectionSummary"),
  saveLibrarySelectionButton: document.getElementById("saveLibrarySelectionButton"),
  problemActionModal: document.getElementById("problemActionModal"),
  closeProblemActionModalButton: document.getElementById("closeProblemActionModalButton"),
  problemActionTitle: document.getElementById("problemActionTitle"),
  problemActionSubtitle: document.getElementById("problemActionSubtitle"),
  problemActionTargetFolderSelect: document.getElementById("problemActionTargetFolderSelect"),
  problemActionStatusText: document.getElementById("problemActionStatusText"),
  confirmProblemActionButton: document.getElementById("confirmProblemActionButton"),
};

let saveTimer = null;
let heartbeatTimer = null;

function cleanText(text) {
  return String(text || "").replaceAll("`", "").replace(/[‘’]/g, "").trim();
}
function escapeHtml(text) {
  return String(text || "").replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");
}
async function requestJson(url, options = {}) {
  const response = await fetch(url, { headers: { "Content-Type": "application/json" }, ...options });
  const contentType = response.headers.get("content-type") || "";
  const payload = contentType.includes("application/json") ? await response.json() : await response.text();
  if (!response.ok) throw new Error(typeof payload === "string" ? payload : payload.message || payload.error || `请求失败: ${response.status}`);
  return payload;
}
function setModalVisible(target, visible) { target.classList.toggle("hidden", !visible); }
function syncModalBodyLock() { document.body.classList.toggle("modal-open", !els.importModal.classList.contains("hidden") || !els.libraryModal.classList.contains("hidden")); }
function openImportModal() { setModalVisible(els.importModal, true); setImportStatus("请选择标准题库文件夹"); syncModalBodyLock(); }
function closeImportModal() { setModalVisible(els.importModal, false); syncModalBodyLock(); }
function openLibraryModal() { setModalVisible(els.libraryModal, true); syncModalBodyLock(); }
function closeLibraryModal() { setModalVisible(els.libraryModal, false); syncModalBodyLock(); }
function openProblemActionModal() { setModalVisible(els.problemActionModal, true); syncModalBodyLock(); }
function closeProblemActionModal() { setModalVisible(els.problemActionModal, false); state.pendingProblemAction = null; syncModalBodyLock(); }
function setImportStatus(text) { els.importStatusText.textContent = text; }
function setLibraryStatus(text) { els.libraryStatusText.textContent = text; }
function setProblemActionStatus(text) { els.problemActionStatusText.textContent = text; }
function getCollapsedFolders() { try { return JSON.parse(localStorage.getItem(STORAGE_KEYS.collapsedFolders) || "[]"); } catch { return []; } }
function setCollapsedFolders(items) { localStorage.setItem(STORAGE_KEYS.collapsedFolders, JSON.stringify(items)); state.collapsedFolderIds = items; }
function toggleCollapsedFolder(folderId) {
  const next = new Set(state.collapsedFolderIds || []);
  if (next.has(folderId)) next.delete(folderId); else next.add(folderId);
  setCollapsedFolders([...next]);
  buildFolderSelections();
}
function renderImportFolderOptions() {
  const folders = (state.libraryState?.folders || []).filter((folder) => !folder.isProtected);
  const current = els.importTargetFolderSelect.value;
  els.importTargetFolderSelect.innerHTML = `<option value="">新建文件夹</option>${folders.map((folder) => `<option value="${folder.folderId}">${escapeHtml(folder.name)}</option>`).join("")}`;
  els.importTargetFolderSelect.value = folders.some((folder) => folder.folderId === current) ? current : "";
  els.importFolderHint.textContent = els.importTargetFolderSelect.value ? "已选择已有文件夹，导入内容会追加进去。" : "未选择已有文件夹时，将按上面的名称新建文件夹。";
}
function openProblemFolderAction(mode, libraryProblemId) {
  const problem = state.libraryState?.problems?.find((item) => item.libraryProblemId === libraryProblemId);
  if (!problem) return;
  const folders = (state.libraryState?.folders || []).filter((folder) => !folder.isProtected && folder.folderId !== problem.folderId);
  els.problemActionTargetFolderSelect.innerHTML = folders.map((folder) => `<option value="${folder.folderId}">${escapeHtml(folder.name)}</option>`).join("");
  state.pendingProblemAction = { mode, libraryProblemId };
  els.problemActionTitle.textContent = mode === "copy" ? "复制到文件夹" : "移动到文件夹";
  els.problemActionSubtitle.textContent = `${problem.code} ${problem.title}`;
  setProblemActionStatus("请选择目标文件夹");
  openProblemActionModal();
}
function setButtonBusy(button, busy, busyText = "处理中...") {
  if (!button) return;
  if (!button.dataset.defaultText) button.dataset.defaultText = button.textContent.trim();
  button.disabled = busy;
  button.classList.toggle("is-busy", busy);
  button.textContent = busy ? busyText : button.dataset.defaultText;
}
async function withButtonBusy(button, busyText, job) {
  setButtonBusy(button, true, busyText);
  try {
    return await job();
  } finally {
    setButtonBusy(button, false);
  }
}
function renderEmptyWorkspace() {
  els.problemTitle.textContent = "当前小题库为空";
  els.problemScore.textContent = "";
  els.problemTimeLimit.textContent = "";
  els.problemMemoryLimit.textContent = "";
  els.problemDescription.textContent = "请先从题库勾选界面选择题目，或在导入界面新增题目。";
  els.problemInputFormat.textContent = "";
  els.problemOutputFormat.textContent = "";
  els.problemNotes.textContent = "";
  els.problemNotesBlock.classList.add("hidden");
  els.problemTags.innerHTML = "";
  els.problemDataList.innerHTML = "<li>当前没有可用题目</li>";
  els.problemRestrictionList.innerHTML = "<li>无</li>";
  els.sampleList.innerHTML = '<div class="sample-card"><div class="sample-card-body">暂无样例</div></div>';
  els.codeEditor.value = "";
  refreshLineNumbers();
  updateHighlight();
  closeCompletions();
  clearJudgeResult({ hideCard: true });
  renderHistory();
  updateNavButtons();
}
function buildFolderSelections() {
  const selected = new Set(state.libraryState?.selectedProblemIds || []);
  const collapsed = new Set(state.collapsedFolderIds || []);
  const folders = state.libraryState?.folders || [];
  const problems = state.libraryState?.problems || [];
  const tree = folders.map((folder) => {
    const items = folder.isProtected ? problems.filter((problem) => !problem.hiddenInBuiltin) : problems.filter((problem) => problem.folderId === folder.folderId);
    const selectedCount = items.filter((problem) => selected.has(problem.libraryProblemId)).length;
    return { folder, items, selectedCount };
  });
  const totalSelected = selected.size;
  els.librarySelectionSummary.textContent = totalSelected ? `已选择 ${totalSelected} 道题进入当前小题库` : "未选择题目";
  els.libraryTree.innerHTML = tree.map(({ folder, items, selectedCount }) => {
    const allChecked = items.length > 0 && selectedCount === items.length;
    const partial = selectedCount > 0 && selectedCount < items.length;
    const isCollapsed = collapsed.has(folder.folderId);
    return `<section class="library-folder"><div class="library-folder-header"><button class="folder-toggle" data-folder-toggle="${folder.folderId}" type="button">${isCollapsed ? "▶" : "▼"}</button><input type="checkbox" data-folder-id="${folder.folderId}" ${allChecked ? "checked" : ""} ${partial ? 'data-partial="true"' : ""} /><span class="library-folder-name">${escapeHtml(folder.name)}</span><span class="library-folder-meta">${selectedCount}/${items.length}</span><div class="problem-row-actions"><button class="ghost-button" data-folder-rename="${folder.folderId}" type="button">重命名</button>${folder.isProtected ? '<span class="folder-badge">总库</span>' : `<button class="danger-button" data-folder-delete="${folder.folderId}" type="button">删除</button>`}</div></div><div class="library-folder-list ${isCollapsed ? "hidden" : ""}">${items.map((problem) => `<label class="library-problem-row"><input type="checkbox" data-problem-id="${problem.libraryProblemId}" ${selected.has(problem.libraryProblemId) ? "checked" : ""} /><span class="library-problem-title">${escapeHtml(problem.code)} ${escapeHtml(problem.title)}</span><span class="library-problem-meta">${escapeHtml((problem.tags || []).join(" / ") || "未分类")}</span><div class="problem-row-actions"><button class="ghost-button" data-problem-rename="${problem.libraryProblemId}" type="button">重命名</button><button class="ghost-button" data-problem-copy="${problem.libraryProblemId}" type="button">复制</button>${problem.canMove ? `<button class="ghost-button" data-problem-move="${problem.libraryProblemId}" type="button">移动</button>` : ''}<button class="danger-button" data-problem-delete="${problem.libraryProblemId}" type="button">删除</button></div></label>`).join("") || '<div class="library-empty">该文件夹暂无题目</div>'}</div></section>`;
  }).join("");
  for (const checkbox of els.libraryTree.querySelectorAll('input[data-partial="true"]')) checkbox.indeterminate = true;
}
async function loadLibraryState() {
  setLibraryStatus("正在加载题库...");
  state.libraryState = await requestJson("/api/library");
  renderImportFolderOptions();
  buildFolderSelections();
  setLibraryStatus(`大题库文件夹 ${state.libraryState.folders.length} 个`);
}
function getCodeStorageKey(problemId) { return `oj_code_${problemId}`; }
function loadCode(problemId) { return localStorage.getItem(getCodeStorageKey(problemId)) || ""; }
function saveCode(problemId, code) { localStorage.setItem(getCodeStorageKey(problemId), code); }
function updateSaveState(text) { els.saveState.textContent = text; }
function scheduleSave() { updateSaveState("正在保存..."); clearTimeout(saveTimer); saveTimer = setTimeout(() => { saveCode(state.currentProblemId, els.codeEditor.value); updateSaveState("已自动保存"); }, 250); }
function refreshLineNumbers() { const lines = Math.max(1, els.codeEditor.value.split("\n").length); els.lineNumbers.textContent = Array.from({ length: lines }, (_, i) => i + 1).join("\n"); }
function applyFontSize() { const px = `${state.editorFontSize}px`; els.codeEditor.style.fontSize = px; els.lineNumbers.style.fontSize = px; els.highlightLayer.style.fontSize = px; }
function syncEditorState({ save = false, closeCompletion = false } = {}) { refreshLineNumbers(); updateHighlight(); if (closeCompletion) closeCompletions(); if (save) scheduleSave(); else renderCompletions(); }
function focusEditorAt(position) { els.codeEditor.selectionStart = position; els.codeEditor.selectionEnd = position; els.codeEditor.focus(); }
function replaceEditorRange(start, end, text, nextCursor = start + text.length, { save = true, closeCompletion = false } = {}) { const value = els.codeEditor.value; els.codeEditor.value = value.slice(0, start) + text + value.slice(end); focusEditorAt(nextCursor); syncEditorState({ save, closeCompletion }); }
function getLineStart(value, position) { return value.lastIndexOf("\n", Math.max(0, position - 1)) + 1; }
function getLineIndent(value, position) { const lineStart = getLineStart(value, position); const line = value.slice(lineStart, position); return (line.match(/^\s*/ ) || [""])[0]; }
function getLineTextBeforeCursor(value, position) { const lineStart = getLineStart(value, position); return value.slice(lineStart, position); }
function getCompletionItems(language) {
  const profile = LANGUAGE_PROFILES[language] || LANGUAGE_PROFILES.cpp;
  const snippetItems = (LANGUAGE_COMPLETIONS[language] || LANGUAGE_COMPLETIONS.cpp).map((item) => ({ ...item, kind: "snippet", detail: "片段" }));
  const keywordItems = profile.keywords.map((label) => ({ label, insert: label, kind: "keyword", detail: "关键字" }));
  const typeItems = profile.types.map((label) => ({ label, insert: label, kind: "type", detail: "类型/容器" }));
  const builtinItems = profile.builtins.map((label) => ({ label, insert: label, kind: "builtin", detail: "内建符号" }));
  const merged = [...snippetItems, ...keywordItems, ...typeItems, ...builtinItems];
  const deduped = new Map();
  for (const item of merged) {
    const key = item.label.toLowerCase();
    if (!deduped.has(key) || deduped.get(key).kind !== "snippet" && item.kind === "snippet") deduped.set(key, item);
  }
  return [...deduped.values()];
}
function getCompletionScore(item, token) {
  const label = item.label.toLowerCase();
  const query = token.toLowerCase();
  const index = label.indexOf(query);
  if (index < 0) return null;
  const kindBias = { builtin: 0, keyword: 1, type: 2, snippet: 3 }[item.kind] ?? 4;
  const prefixPenalty = index === 0 ? 0 : 20 + index;
  const lengthPenalty = Math.max(0, label.length - query.length);
  return prefixPenalty + kindBias * 3 + lengthPenalty / 100;
}
function getHistory() { try { return JSON.parse(localStorage.getItem(STORAGE_KEYS.history) || "[]"); } catch { return []; } }
function setHistory(items) { localStorage.setItem(STORAGE_KEYS.history, JSON.stringify(items)); state.history = items; }
function renderHistory() { const items = state.history.filter((item) => item.problemId === state.currentProblemId).slice(0, 10); if (!items.length) { els.historyList.innerHTML = '<div class="history-empty">暂无提交历史</div>'; return; } els.historyList.innerHTML = items.map((item) => `<article class="history-item"><div class="history-item-time">${escapeHtml(item.time)}</div><div class="history-item-main"><strong>${escapeHtml(item.headline)}</strong><span>${item.passed}/${item.total}</span></div></article>`).join(""); }
function appendHistory(result) { const total = result.totalScore || (result.tests ? result.tests.length : 10); const next = [{ problemId: state.currentProblemId, time: result.lastSubmitTime || new Date().toLocaleString(), passed: result.score || 0, total, headline: result.headline || '提交完成' }, ...state.history].slice(0, 20); setHistory(next); renderHistory(); }
function renderProblemMenu() { els.problemPickerMenu.innerHTML = state.problems.map((problem) => `<button class="problem-picker-item ${problem.id === state.currentProblemId ? 'is-active' : ''}" data-problem-id="${problem.id}">${problem.id}. ${escapeHtml(cleanText(problem.code))} ${escapeHtml(cleanText(problem.title))}</button>`).join(''); }
function updateNavButtons() {
  const idx = state.problems.findIndex((p) => p.id === state.currentProblemId);
  els.prevProblemButton.disabled = idx <= 0;
  els.nextProblemButton.disabled = idx < 0 || idx >= state.problems.length - 1;
}
function renderTags(tags) { els.problemTags.innerHTML = (tags || []).map((tag) => `<span class="tag-chip">${escapeHtml(tag)}</span>`).join(''); }
function renderInfoList(target, items, fallback) { const arr = (items && items.length) ? items : [fallback]; target.innerHTML = arr.map((item) => `<li>${escapeHtml(cleanText(item))}</li>`).join(''); }

function renderProblemImages(images) {
  const items = (images || []).filter((item) => item && item.src);
  if (!items.length) {
    els.problemImageList.innerHTML = '';
    els.problemImageBlock.classList.add('hidden');
    return;
  }
  els.problemImageList.innerHTML = items.map((item, index) => {
    const src = String(item.src || '').trim();
    const alt = cleanText(item.alt || item.caption || `题面图片 ${index + 1}`);
    const caption = cleanText(item.caption || '');
    return `<figure class="problem-image-card"><img src="${escapeHtml(src)}" alt="${escapeHtml(alt)}" loading="lazy" />${caption ? `<figcaption class="problem-image-caption">${escapeHtml(caption)}</figcaption>` : ''}</figure>`;
  }).join('');
  els.problemImageBlock.classList.remove('hidden');
}
function renderSamples(samples) {
  const sampleItems = (samples || []).slice(0, 2);
  if (!sampleItems.length) { els.sampleList.innerHTML = '<div class="sample-card"><div class="sample-card-body">暂无样例</div></div>'; return; }
  els.sampleList.innerHTML = sampleItems.map((sample, index) => {
    const inputText = cleanText(sample.input); const outputText = cleanText(sample.output); const desc = cleanText(sample.description || sample.title || `样例 ${index+1}`);
    return `<article class="sample-card"><div class="sample-card-header"><strong>${escapeHtml(sample.title || `样例 ${index + 1}`)}</strong><button class="sample-copy" data-copy="${escapeHtml(inputText)}">复制输入</button></div><div class="sample-card-body"><div class="sample-section-title">样例说明</div><pre class="sample-pre">${escapeHtml(desc)}</pre><div class="sample-section-title">输入 #${index+1}</div><pre class="sample-pre">${escapeHtml(inputText)}</pre><div class="sample-section-title">输出 #${index+1}</div><pre class="sample-pre">${escapeHtml(outputText)}</pre></div></article>`;
  }).join('');
}
function setSubmitting(active) { state.isSubmitting = active; els.submitButton.disabled = active; els.submitButtonText.textContent = active ? '正在提交...' : '提交'; els.submitSpinner.classList.toggle('hidden', !active); }
function clearJudgeResult({ hideCard = true } = {}) { state.submitSeq += 1; setSubmitting(false); els.resultHeadline.classList.remove('is-loading'); els.lastSubmitTime.textContent = '-'; els.scoreText.textContent = '0/10'; els.resultHeadline.textContent = '等待提交'; els.compilerOutput.textContent = ''; els.statMemory.textContent='-'; els.statCpu.textContent='-'; els.statWall.textContent='-'; els.judgeTable.classList.add('hidden'); els.judgeTableBody.innerHTML=''; if (hideCard) els.resultCard.classList.add('hidden'); }
function renderProblem(problem) {
  clearJudgeResult({ hideCard: true });
  const metaItems = [];
  if (problem.supportedLanguages && problem.supportedLanguages.length) {
    metaItems.push(`语言限制：${problem.supportedLanguages.join('/')}`);
  }
  if (problem.timeLimit) {
    metaItems.push(`时间限制：${problem.timeLimit}`);
  }
  if (problem.memoryLimit) {
    metaItems.push(`内存限制：${problem.memoryLimit}`);
  }
  for (const item of (problem.restrictions || [])) {
    metaItems.push(item);
  }
  if (!metaItems.length) {
    metaItems.push('代码限制：无特殊限制');
  }
  els.problemTitle.textContent = `${problem.id}. ${cleanText(problem.code)} ${cleanText(problem.title)}`;
  els.problemScore.textContent = metaItems[0] || '';
  els.problemTimeLimit.textContent = metaItems[1] || '';
  els.problemMemoryLimit.textContent = metaItems[2] || '';
  els.problemScore.classList.toggle('hidden', !metaItems[0]);
  els.problemTimeLimit.classList.toggle('hidden', !metaItems[1]);
  els.problemMemoryLimit.classList.toggle('hidden', !metaItems[2]);
  els.problemDescription.textContent = cleanText(problem.description) || '暂无描述';
  renderProblemImages(problem.statementImages || []);
  els.problemInputFormat.textContent = cleanText(problem.inputFormat) || '暂无输入格式';
  els.problemOutputFormat.textContent = cleanText(problem.outputFormat) || '暂无输出格式';
  els.problemNotes.textContent = cleanText(problem.notes);
  els.problemNotesBlock.classList.toggle('hidden', !cleanText(problem.notes));
  renderTags(problem.tags || []);
  renderInfoList(els.problemDataList, problem.dataHints || [], '请结合题面理解输入规模与数据约定');
  renderInfoList(els.problemRestrictionList, problem.restrictions || [], '无特殊限制');
  renderSamples(problem.samples || []);
  renderProblemMenu();
  updateNavButtons();
  els.codeEditor.value = loadCode(problem.id);
  refreshLineNumbers();
  updateHighlight();
  closeCompletions();
  updateSaveState(els.codeEditor.value ? '已恢复草稿' : '未保存');
  renderHistory();
}

function getCurrentTokenInfo() { const pos = els.codeEditor.selectionStart; const text = els.codeEditor.value.slice(0,pos); const match = text.match(/(?:[A-Za-z_][A-Za-z0-9_]*::|[A-Za-z_][A-Za-z0-9_]*\.)?([A-Za-z_][A-Za-z0-9_]*)$/); if(!match || !match[1]) return null; return { token: match[1], start: pos - match[1].length, end: pos }; }
function closeCompletions() { state.completionItems = []; state.completionIndex = 0; els.completionBox.classList.add('hidden'); els.completionList.innerHTML = ''; }
function renderCompletions() {
  const tokenInfo = getCurrentTokenInfo(); if (!tokenInfo || tokenInfo.token.length < 1) { closeCompletions(); return; }
  const language = els.languageSelect.value;
  const candidates = getCompletionItems(language);
  const matches = candidates.map((item) => ({ item, score: getCompletionScore(item, tokenInfo.token) })).filter((entry) => entry.score !== null).sort((a, b) => a.score - b.score || a.item.label.localeCompare(b.item.label)).slice(0,10).map((entry) => entry.item);
  if (!matches.length) { closeCompletions(); return; }
  state.completionItems = matches; state.completionIndex = Math.min(state.completionIndex, matches.length - 1);
  els.completionList.innerHTML = matches.map((item,index) => `<button class="completion-item ${index===state.completionIndex?'is-active':''}" data-index="${index}" type="button"><span class="completion-main"><span class="completion-label">${escapeHtml(item.label)}</span><span class="completion-kind">${escapeHtml(item.detail || item.kind || "")}</span></span><code>${escapeHtml(item.insert)}</code></button>`).join('');
  const beforeToken = els.codeEditor.value.slice(0, tokenInfo.start);
  const line = beforeToken.split('\n').length;
  const column = beforeToken.length - beforeToken.lastIndexOf('\n') - 1;
  const top = Math.max(12, line * (state.editorFontSize*1.7) - els.codeEditor.scrollTop + 12);
  const left = Math.max(12, Math.min(els.editorPanel.clientWidth - 340, 16 + column * (state.editorFontSize * 0.62) - els.codeEditor.scrollLeft));
  els.completionBox.style.top = `${top}px`; els.completionBox.style.left = `${left}px`; els.completionBox.classList.remove('hidden');
}
function applyCompletion(index = state.completionIndex, mode = "insert") {
  const tokenInfo = getCurrentTokenInfo();
  if (!tokenInfo || !state.completionItems.length) return false;
  const choice = state.completionItems[index];
  if (!choice) return false;
  const completionText = mode === "label" ? choice.label : choice.insert;
  const before = els.codeEditor.value.slice(0, tokenInfo.start);
  const after = els.codeEditor.value.slice(tokenInfo.end);
  els.codeEditor.value = before + completionText + after;
  const nextPos = before.length + completionText.length;
  els.codeEditor.selectionStart = nextPos;
  els.codeEditor.selectionEnd = nextPos;
  refreshLineNumbers();
  updateHighlight();
  closeCompletions();
  scheduleSave();
  return true;
}
function getBracketMatches(code, cursor) { const opens='([{', closes=')]}'; const chars=code.split(''); const around=[cursor-1,cursor]; for(const idx of around){ if(idx<0||idx>=chars.length) continue; const ch=chars[idx]; const oi=opens.indexOf(ch); const ci=closes.indexOf(ch); if(oi>=0){ const target=closes[oi]; let depth=0; for(let i=idx;i<chars.length;i++){ if(chars[i]===ch) depth++; if(chars[i]===target) depth--; if(depth===0) return new Set([idx,i]); } } if(ci>=0){ const target=opens[ci]; let depth=0; for(let i=idx;i>=0;i--){ if(chars[i]===ch) depth++; if(chars[i]===target) depth--; if(depth===0) return new Set([i,idx]); } } } return new Set(); }
function classifyIdentifier(word, lang) { const profile = LANGUAGE_PROFILES[lang] || LANGUAGE_PROFILES.cpp; if(profile.keywords.includes(word)) return 'token-keyword'; if(profile.types.includes(word)) return 'token-type'; if(profile.builtins.includes(word)) return 'token-builtin'; return ''; }
function tokenize(code, lang, matchSet) {
  const out=[]; let i=0;
  while(i<code.length){ const ch=code[i];
    if(ch==='/' && code[i+1]==='/'){ let j=i; while(j<code.length && code[j] !== '\n') j++; out.push({text:code.slice(i,j), cls:'token-comment', start:i}); i=j; continue; }
    if(ch==='"' || ch==="'"){ let j=i+1; while(j<code.length){ if(code[j]==='\\'){ j+=2; continue; } if(code[j]===ch){ j++; break; } j++; } out.push({text:code.slice(i,j), cls:'token-string', start:i}); i=j; continue; }
    if(/\d/.test(ch)){ let j=i+1; while(j<code.length && /[\d.]/.test(code[j])) j++; out.push({text:code.slice(i,j), cls:'token-number', start:i}); i=j; continue; }
    if(/[A-Za-z_]/.test(ch)){ let j=i+1; while(j<code.length && /[A-Za-z0-9_]/.test(code[j])) j++; const word=code.slice(i,j); out.push({text:word, cls:classifyIdentifier(word,lang), start:i}); i=j; continue; }
    out.push({text:ch, cls:'', start:i}); i++; }
  return out.map((token) => {
    let html = '';
    for(let k=0;k<token.text.length;k++){
      const rawCh = token.text[k];
      const globalIndex = token.start + k;
      let esc = escapeHtml(rawCh);
      if(rawCh === ' ') esc='&nbsp;';
      if(rawCh === '\n') esc='<br>';
      if(rawCh === '\t') esc='&nbsp;&nbsp;&nbsp;&nbsp;';
      if(matchSet.has(globalIndex) && '()[]{}'.includes(rawCh)) esc = `<span class="token-bracket-match">${esc}</span>`;
      html += esc;
    }
    return token.cls ? `<span class="${token.cls}">${html}</span>` : html;
  }).join('');
}
function updateHighlight() { const matchSet = getBracketMatches(els.codeEditor.value, els.codeEditor.selectionStart); els.highlightLayer.innerHTML = tokenize(els.codeEditor.value, els.languageSelect.value, matchSet); els.highlightLayer.scrollTop = els.codeEditor.scrollTop; els.highlightLayer.scrollLeft = els.codeEditor.scrollLeft; }
function handlePairInsertion(key) {
  const closing = AUTO_PAIR_MAP[key];
  if (!closing) return false;
  const start = els.codeEditor.selectionStart;
  const end = els.codeEditor.selectionEnd;
  const selected = els.codeEditor.value.slice(start, end);
  const wrapped = selected ? `${key}${selected}${closing}` : `${key}${closing}`;
  const nextCursor = start + 1 + (selected ? selected.length : 0);
  replaceEditorRange(start, end, wrapped, nextCursor, { save: true, closeCompletion: true });
  return true;
}
function handleClosingPairSkip(key) {
  const start = els.codeEditor.selectionStart;
  const end = els.codeEditor.selectionEnd;
  if (start !== end) return false;
  if (els.codeEditor.value[start] !== key) return false;
  focusEditorAt(start + 1);
  updateHighlight();
  renderCompletions();
  return true;
}
function handleBackspacePair() {
  const start = els.codeEditor.selectionStart;
  const end = els.codeEditor.selectionEnd;
  if (start !== end || start === 0) return false;
  const prev = els.codeEditor.value[start - 1];
  const next = els.codeEditor.value[start];
  if (AUTO_PAIR_MAP[prev] !== next) return false;
  replaceEditorRange(start - 1, start + 1, "", start - 1, { save: true, closeCompletion: true });
  return true;
}
function handleEnterIndent() {
  const start = els.codeEditor.selectionStart;
  const end = els.codeEditor.selectionEnd;
  const value = els.codeEditor.value;
  const currentIndent = getLineIndent(value, start);
  const lineTextBeforeCursor = getLineTextBeforeCursor(value, start).trimEnd();
  const afterChar = value[end] || "";
  const opensBlock = ["{", "[", "("].includes(lineTextBeforeCursor.slice(-1));
  const pythonIndent = els.languageSelect.value === "python" && lineTextBeforeCursor.endsWith(":");
  const shouldIncrease = opensBlock || pythonIndent;
  const shouldSplitPair = shouldIncrease && ")}]".includes(afterChar);
  const innerIndent = shouldIncrease ? currentIndent + INDENT_UNIT : currentIndent;
  const text = shouldSplitPair ? `\n${innerIndent}\n${currentIndent}` : `\n${innerIndent}`;
  const nextCursor = start + innerIndent.length + 1;
  replaceEditorRange(start, end, text, nextCursor, { save: true, closeCompletion: true });
  return true;
}
function handleTabIndent(outdent = false) {
  const start = els.codeEditor.selectionStart;
  const end = els.codeEditor.selectionEnd;
  const value = els.codeEditor.value;
  if (start === end && !value.slice(getLineStart(value, start), start).includes("\n")) {
    if (outdent) {
      const lineStart = getLineStart(value, start);
      const removable = value.slice(lineStart, Math.min(lineStart + INDENT_UNIT.length, value.length)).match(/^\s{1,4}/);
      if (!removable) return true;
      replaceEditorRange(lineStart, lineStart + removable[0].length, "", start - removable[0].length, { save: true });
      return true;
    }
    replaceEditorRange(start, end, INDENT_UNIT, start + INDENT_UNIT.length, { save: true });
    return true;
  }
  const selectionStartLine = getLineStart(value, start);
  const selectionEndLine = getLineStart(value, end);
  const selectedText = value.slice(selectionStartLine, end);
  const lines = selectedText.split("\n");
  const transformed = lines.map((line) => {
    if (!outdent) return INDENT_UNIT + line;
    return line.startsWith(INDENT_UNIT) ? line.slice(INDENT_UNIT.length) : line.replace(/^\s{1,4}/, "");
  }).join("\n");
  const removed = selectedText.length - transformed.length;
  const added = transformed.length - selectedText.length;
  replaceEditorRange(selectionStartLine, end, transformed, outdent ? Math.max(selectionStartLine, start - Math.min(INDENT_UNIT.length, start - selectionStartLine)) : start + INDENT_UNIT.length, { save: true });
  els.codeEditor.selectionStart = outdent ? Math.max(selectionStartLine, start - Math.min(INDENT_UNIT.length, start - selectionStartLine)) : start + INDENT_UNIT.length;
  els.codeEditor.selectionEnd = outdent ? end - Math.max(0, removed) : end + (lines.length * INDENT_UNIT.length);
  updateHighlight();
  renderCompletions();
  scheduleSave();
  return true;
}
function switchMobilePanel(panel) { els.mobileTabs.forEach((button)=>button.classList.toggle('is-active', button.dataset.panel===panel)); els.problemPanel.classList.toggle('is-active-mobile', panel==='problem'); els.editorPanel.classList.toggle('is-active-mobile', panel!=='problem'); if(panel==='editor') els.consolePanel.classList.add('is-collapsed'); if(panel==='console') els.consolePanel.classList.remove('is-collapsed'); }
async function loadProblem(problemId){ const loadSeq=++state.submitSeq; const problem = await requestJson(`/api/problems/${problemId}`); if(loadSeq!==state.submitSeq) return; state.currentProblemId=problemId; renderProblem(problem); }
function renderJudgeResult(result, seqAtSubmit, problemIdAtSubmit){ if(seqAtSubmit!==state.submitSeq||problemIdAtSubmit!==state.currentProblemId) return; const total=result.totalScore || (result.tests ? result.tests.length : 10); els.resultCard.classList.remove('hidden'); els.lastSubmitTime.textContent=result.lastSubmitTime||'-'; els.scoreText.textContent=`${result.score||0}/${total}`; els.resultHeadline.textContent=result.headline||'提交完成'; els.resultHeadline.classList.remove('is-loading'); els.compilerOutput.textContent=result.compilerMessage||result.summary||''; els.statMemory.textContent=result.summary?.memory||'-'; els.statCpu.textContent=result.summary?.cpu||'-'; els.statWall.textContent=result.summary?.wall||'-'; if(result.tests&&result.tests.length>0){ els.judgeTable.classList.remove('hidden'); els.judgeTableBody.innerHTML=result.tests.map((item)=>`<tr><td>${escapeHtml(item.name)}</td><td>${escapeHtml(item.result)}</td></tr>`).join(''); } else { els.judgeTable.classList.add('hidden'); els.judgeTableBody.innerHTML=''; } appendHistory(result); setSubmitting(false); els.consolePanel.classList.remove('is-collapsed'); if(window.innerWidth<=980) switchMobilePanel('console'); }
async function importPackageFolder(files){
  const list=[...files];
  if(!list.length) return;
  const fileMap=new Map();
  list.forEach((file)=>{ const path=(file.webkitRelativePath||file.name).replaceAll('\\','/'); fileMap.set(path,file); });
  const manifestEntry=[...fileMap.keys()].find((path)=>/(^|\/)manifest\.json$/i.test(path)&&!/problem_\d+\/manifest\.json$/i.test(path));
  if(!manifestEntry){ throw new Error('未找到根目录 manifest.json，无法导入标准题库。'); }
  const manifest=JSON.parse(await fileMap.get(manifestEntry).text());
  const rootPrefix=manifestEntry.slice(0,-'manifest.json'.length);
  const packageData={ name: manifest.name || '导入题库', problems: [] };
  for(const meta of manifest.problems||[]){
    const problemDir=`${rootPrefix}problem_${String(meta.id).padStart(2,'0')}/`;
    const problemJsonPath=`${problemDir}problem.json`;
    const statement=fileMap.has(problemJsonPath)?JSON.parse(await fileMap.get(problemJsonPath).text()):{};
    const cases=[];
    for(const caseMeta of meta.cases||[]){
      const inputPath=`${problemDir}${caseMeta.input_file}`;
      const outputPath=`${problemDir}${caseMeta.output_file}`;
      cases.push({ name:caseMeta.name, description:caseMeta.description||'', points:caseMeta.points||1, input:fileMap.has(inputPath)?await fileMap.get(inputPath).text():'', expected:fileMap.has(outputPath)?await fileMap.get(outputPath).text():'' });
    }
    packageData.problems.push({ id:meta.id, code:statement.code||meta.slug||`P${String(meta.id).padStart(4,'0')}`, title:statement.title||meta.title||`题目 ${meta.id}`, score:meta.full_score||cases.length, full_score:meta.full_score||cases.length, timeLimit:statement.timeLimit||'1000ms', memoryLimit:statement.memoryLimit||'256MB', description:statement.description||'', inputFormat:statement.inputFormat||statement.input||'', outputFormat:statement.outputFormat||statement.output||'', notes:statement.notes||'', samples:statement.samples||[], cases, tags:statement.tags||['导入题库'], dataHints:statement.dataHints||['请以导入题库中的约定为准'], restrictions:statement.restrictions||[], supportedLanguages:statement.supportedLanguages||['c','cpp','java','python'], draftWarnings:statement.draftWarnings||[] });
  }
  const folderName = els.importFolderNameInput.value.trim() || packageData.name || "标准题库导入";
  await requestJson('/api/library/import-package',{method:'POST',body:JSON.stringify({ folderName, targetFolderId: els.importTargetFolderSelect.value, packageData, selectAdded: els.selectAddedProblemsCheckbox.checked })});
  state.packageName=packageData.name;
  setImportStatus(`已导入 ${packageData.problems.length} 道标准题目`);
  await loadLibraryState();
  await bootstrap();
}
async function bootstrap(){
  state.history=getHistory();
  state.problems=await requestJson('/api/problems');
  renderProblemMenu();
  if(!state.problems.length){ renderEmptyWorkspace(); return; }
  if(!state.problems.find((item)=>item.id===state.currentProblemId)) state.currentProblemId=state.problems[0]?.id||1;
  await loadProblem(state.currentProblemId);
}
function startHeartbeat(){ clearInterval(heartbeatTimer); heartbeatTimer=setInterval(()=>{ fetch('/api/ping',{method:'POST',keepalive:true}).catch(()=>{}); },15000); }

els.problemPickerButton.addEventListener('click',()=>els.problemPickerMenu.classList.toggle('hidden'));
els.prevProblemButton.addEventListener('click', async()=>{ const idx=state.problems.findIndex((p)=>p.id===state.currentProblemId); if(idx>0) await loadProblem(state.problems[idx-1].id); });
els.nextProblemButton.addEventListener('click', async()=>{ const idx=state.problems.findIndex((p)=>p.id===state.currentProblemId); if(idx>=0&&idx<state.problems.length-1) await loadProblem(state.problems[idx+1].id); });
els.consoleGrip.addEventListener('click',()=>els.consolePanel.classList.toggle('is-collapsed'));
els.importFolderButton.addEventListener('click',async()=>{ openImportModal(); if (!state.libraryState) await loadLibraryState(); else renderImportFolderOptions(); });
els.libraryManagerButton.addEventListener('click',async()=>{ openLibraryModal(); await withButtonBusy(els.libraryManagerButton, "加载中...", async()=>{ await loadLibraryState(); }); });
els.closeImportModalButton.addEventListener('click',()=>closeImportModal());
els.closeLibraryModalButton.addEventListener('click',()=>closeLibraryModal());
els.closeProblemActionModalButton.addEventListener('click',()=>closeProblemActionModal());
document.querySelectorAll('[data-close-modal]').forEach((item)=>item.addEventListener('click',()=>{ closeImportModal(); closeLibraryModal(); closeProblemActionModal(); }));
els.importTargetFolderSelect.addEventListener('change',()=>renderImportFolderOptions());
els.pickPackageFolderButton.addEventListener('click',()=>{ setImportStatus("请选择标准题库文件夹..."); els.folderInput.click(); });
els.folderInput.addEventListener('change',async()=>{ try{ await withButtonBusy(els.pickPackageFolderButton, "导入中...", async()=>{ await importPackageFolder(els.folderInput.files); }); }catch(error){ setImportStatus(error.message || '导入标准题库失败'); alert(error.message||'导入标准题库失败'); } els.folderInput.value=''; });
els.submitPackageImportButton.addEventListener('click',()=>{ setImportStatus("请选择标准题库文件夹..."); els.folderInput.click(); });
els.createLibraryFolderButton.addEventListener('click',async()=>{
  const folderName = els.newLibraryFolderInput.value.trim();
  if (!folderName) { setLibraryStatus("请输入文件夹名称"); return; }
  try {
    await withButtonBusy(els.createLibraryFolderButton, "创建中...", async()=>{
      await requestJson('/api/library/folders',{ method:'POST', body: JSON.stringify({ folderName }) });
      els.newLibraryFolderInput.value = "";
      await loadLibraryState();
      setLibraryStatus(`已新建文件夹：${folderName}`);
    });
  } catch (error) {
    setLibraryStatus(error.message || '创建文件夹失败');
    alert(error.message || '创建文件夹失败');
  }
});
els.refreshLibraryButton.addEventListener('click',async()=>{ await withButtonBusy(els.refreshLibraryButton, "刷新中...", async()=>{ await loadLibraryState(); }); });
els.libraryTree.addEventListener('click',async(event)=>{
  const toggleButton = event.target.closest('[data-folder-toggle]');
  if(toggleButton){
    toggleCollapsedFolder(toggleButton.dataset.folderToggle);
    return;
  }
  const deleteFolderButton = event.target.closest('[data-folder-delete]');
  if(deleteFolderButton){
    const folderId = deleteFolderButton.dataset.folderDelete;
    const folder = state.libraryState?.folders?.find((item)=>item.folderId===folderId);
    if(!folder) return;
    if(!confirm(`删除文件夹“${folder.name}”及其中题目？`)) return;
    try{
      await withButtonBusy(deleteFolderButton, "删除中...", async()=>{
        await requestJson('/api/library/folders/delete',{ method:'POST', body: JSON.stringify({ folderId }) });
        await loadLibraryState();
        await bootstrap();
      });
    }catch(error){
      setLibraryStatus(error.message || '删除文件夹失败');
      alert(error.message || '删除文件夹失败');
    }
    return;
  }
  const renameFolderButton = event.target.closest('[data-folder-rename]');
  if(renameFolderButton){
    const folderId = renameFolderButton.dataset.folderRename;
    const folder = state.libraryState?.folders?.find((item)=>item.folderId===folderId);
    if(!folder) return;
    const folderName = prompt('输入新的文件夹名称', folder.name);
    if(folderName === null) return;
    const nextName = folderName.trim();
    if(!nextName || nextName === folder.name) return;
    try{
      await withButtonBusy(renameFolderButton, "保存中...", async()=>{
        await requestJson('/api/library/folders/rename',{ method:'POST', body: JSON.stringify({ folderId, folderName: nextName }) });
        await loadLibraryState();
      });
      setLibraryStatus(`已重命名文件夹：${nextName}`);
    }catch(error){
      setLibraryStatus(error.message || '重命名文件夹失败');
      alert(error.message || '重命名文件夹失败');
    }
    return;
  }
  const deleteProblemButton = event.target.closest('[data-problem-delete]');
  if(deleteProblemButton){
    const libraryProblemId = deleteProblemButton.dataset.problemDelete;
    const problem = state.libraryState?.problems?.find((item)=>item.libraryProblemId===libraryProblemId);
    const folder = state.libraryState?.folders?.find((item)=>item.folderId===problem?.folderId);
    const message = folder?.isProtected
      ? `这道题位于总题库，删除后会直接从总题库移除。\n\n题目：${problem?.title || ""}\n\n确认继续？`
      : '将这道题从当前文件夹移除，是否继续？';
    if(!confirm(message)) return;
    try{
      await withButtonBusy(deleteProblemButton, "移除中...", async()=>{
        await requestJson('/api/library/problems/delete',{ method:'POST', body: JSON.stringify({ libraryProblemId }) });
        await loadLibraryState();
        await bootstrap();
      });
    }catch(error){
      setLibraryStatus(error.message || '移除题目失败');
      alert(error.message || '移除题目失败');
    }
    return;
  }
  const renameProblemButton = event.target.closest('[data-problem-rename]');
  if(renameProblemButton){
    const libraryProblemId = renameProblemButton.dataset.problemRename;
    const problem = state.libraryState?.problems?.find((item)=>item.libraryProblemId===libraryProblemId);
    if(!problem) return;
    const nextTitleRaw = prompt('输入新的题目名称', problem.title);
    if(nextTitleRaw === null) return;
    const nextTitle = nextTitleRaw.trim();
    if(!nextTitle || nextTitle === problem.title) return;
    try{
      await withButtonBusy(renameProblemButton, "保存中...", async()=>{
        await requestJson('/api/library/problems/rename',{ method:'POST', body: JSON.stringify({ libraryProblemId, title: nextTitle }) });
        await loadLibraryState();
        await bootstrap();
      });
      setLibraryStatus(`已重命名题目：${nextTitle}`);
    }catch(error){
      setLibraryStatus(error.message || '重命名题目失败');
      alert(error.message || '重命名题目失败');
    }
    return;
  }
  const copyProblemButton = event.target.closest('[data-problem-copy]');
  if(copyProblemButton){
    openProblemFolderAction('copy', copyProblemButton.dataset.problemCopy);
    return;
  }
  const moveProblemButton = event.target.closest('[data-problem-move]');
  if(moveProblemButton){
    openProblemFolderAction('move', moveProblemButton.dataset.problemMove);
  }
});
els.libraryTree.addEventListener('change',(event)=>{
  if(!state.libraryState) return;
  const selected = new Set(state.libraryState.selectedProblemIds || []);
  const folderBox = event.target.closest('[data-folder-id]');
  if(folderBox){
    const folderId = folderBox.dataset.folderId;
    const folder = state.libraryState?.folders?.find((item)=>item.folderId===folderId);
    const targetProblems = folder?.isProtected ? state.libraryState.problems.filter((item)=>!item.hiddenInBuiltin) : state.libraryState.problems.filter((item)=>item.folderId===folderId);
    for(const problem of targetProblems){
      if(folderBox.checked) selected.add(problem.libraryProblemId); else selected.delete(problem.libraryProblemId);
    }
    state.libraryState.selectedProblemIds = [...selected];
    buildFolderSelections();
    return;
  }
  const problemBox = event.target.closest('[data-problem-id]');
  if(problemBox){
    if(problemBox.checked) selected.add(problemBox.dataset.problemId); else selected.delete(problemBox.dataset.problemId);
    state.libraryState.selectedProblemIds = [...selected];
    buildFolderSelections();
  }
});
els.saveLibrarySelectionButton.addEventListener('click',async()=>{
  try{
    const selectedProblemIds = state.libraryState?.selectedProblemIds || [];
    await withButtonBusy(els.saveLibrarySelectionButton, "应用中...", async()=>{
      await requestJson('/api/library/select',{ method:'POST', body: JSON.stringify({ selectedProblemIds }) });
      setLibraryStatus(`已应用 ${selectedProblemIds.length} 道题`);
      await bootstrap();
    });
  }catch(error){
    setLibraryStatus(error.message || '应用失败');
    alert(error.message || '应用失败');
  }
});
els.confirmProblemActionButton.addEventListener('click',async()=>{
  const action = state.pendingProblemAction;
  if(!action) return;
  const targetFolderId = els.problemActionTargetFolderSelect.value;
  if(!targetFolderId){ setProblemActionStatus('请选择目标文件夹'); return; }
  try{
    await withButtonBusy(els.confirmProblemActionButton, action.mode === 'copy' ? '复制中...' : '移动中...', async()=>{
      await requestJson(`/api/library/problems/${action.mode}`,{ method:'POST', body: JSON.stringify({ libraryProblemId: action.libraryProblemId, targetFolderId }) });
      await loadLibraryState();
      await bootstrap();
      setProblemActionStatus(action.mode === 'copy' ? '复制完成' : '移动完成');
      closeProblemActionModal();
    });
  }catch(error){
    setProblemActionStatus(error.message || '操作失败');
    alert(error.message || '操作失败');
  }
});
document.addEventListener('click',(event)=>{ if(!event.target.closest('.problem-picker')) els.problemPickerMenu.classList.add('hidden'); });
els.problemPickerMenu.addEventListener('click',async(event)=>{ const button=event.target.closest('[data-problem-id]'); if(!button) return; els.problemPickerMenu.classList.add('hidden'); await loadProblem(Number(button.dataset.problemId)); });
els.codeEditor.addEventListener('input',()=>{ refreshLineNumbers(); updateHighlight(); scheduleSave(); renderCompletions(); });
els.codeEditor.addEventListener('scroll',()=>{ els.lineNumbers.scrollTop=els.codeEditor.scrollTop; updateHighlight(); renderCompletions(); });
els.codeEditor.addEventListener('click',()=>{ updateHighlight(); renderCompletions(); });
els.codeEditor.addEventListener('keyup',(event)=>{ updateHighlight(); if(!['ArrowUp','ArrowDown','Enter','Tab','Escape'].includes(event.key)) renderCompletions(); });
els.codeEditor.addEventListener('keydown',(event)=>{
  if(state.completionItems.length>0){
    if(event.key==='ArrowDown'){ event.preventDefault(); state.completionIndex=(state.completionIndex+1)%state.completionItems.length; renderCompletions(); return; }
    if(event.key==='ArrowUp'){ event.preventDefault(); state.completionIndex=(state.completionIndex-1+state.completionItems.length)%state.completionItems.length; renderCompletions(); return; }
    if(event.key==='Tab'){ event.preventDefault(); applyCompletion(state.completionIndex, "label"); return; }
    if(event.key==='Enter'){ event.preventDefault(); applyCompletion(state.completionIndex, "insert"); return; }
    if(event.key==='Escape'){ event.preventDefault(); closeCompletions(); return; }
  }
  if(event.key==='Tab'){ event.preventDefault(); handleTabIndent(event.shiftKey); return; }
  if(event.key==='Enter'){ event.preventDefault(); handleEnterIndent(); return; }
  if(event.key==='Backspace' && handleBackspacePair()){ event.preventDefault(); return; }
  if(event.key in AUTO_PAIR_MAP){ event.preventDefault(); handlePairInsertion(event.key); return; }
  if(CLOSING_PAIR_SET.has(event.key) && handleClosingPairSkip(event.key)){ event.preventDefault(); return; }
});
els.completionList.addEventListener('click',(event)=>{ const button=event.target.closest('[data-index]'); if(!button) return; applyCompletion(Number(button.dataset.index)); els.codeEditor.focus(); });
els.languageSelect.addEventListener('change',()=>{ updateHighlight(); renderCompletions(); });
els.fontSizeSelect.addEventListener('change',()=>{ state.editorFontSize=Number(els.fontSizeSelect.value); applyFontSize(); updateHighlight(); renderCompletions(); });
els.closeConsoleButton.addEventListener('click',()=>els.consolePanel.classList.add('is-collapsed'));
els.clearHistoryButton.addEventListener('click',()=>{ setHistory(state.history.filter((item)=>item.problemId!==state.currentProblemId)); renderHistory(); });
els.sampleList.addEventListener('click',async(event)=>{ const button=event.target.closest('[data-copy]'); if(!button) return; const parser=new DOMParser(); const doc=parser.parseFromString(`<!doctype html><body>${button.dataset.copy}</body>`,'text/html'); await navigator.clipboard.writeText((doc.body.textContent||'')); button.textContent='已复制'; setTimeout(()=>{ button.textContent='复制输入'; },1200); });
els.submitButton.addEventListener('click',async()=>{ if(state.isSubmitting) return; const selectedLanguage=els.languageSelect.value; const seqAtSubmit=++state.submitSeq; const problemIdAtSubmit=state.currentProblemId; saveCode(problemIdAtSubmit,els.codeEditor.value); updateSaveState('已自动保存'); setSubmitting(true); els.resultCard.classList.remove('hidden'); els.resultHeadline.textContent='正在提交，请稍候...'; els.resultHeadline.classList.add('is-loading'); els.compilerOutput.textContent=''; els.judgeTable.classList.add('hidden'); els.judgeTableBody.innerHTML=''; els.consolePanel.classList.remove('is-collapsed'); try { const result=await requestJson('/api/judge',{method:'POST',body:JSON.stringify({problemId:problemIdAtSubmit,language:selectedLanguage,code:els.codeEditor.value})}); renderJudgeResult(result,seqAtSubmit,problemIdAtSubmit); } catch(error){ if(seqAtSubmit===state.submitSeq&&problemIdAtSubmit===state.currentProblemId){ els.resultCard.classList.remove('hidden'); els.resultHeadline.textContent='提交失败'; els.resultHeadline.classList.remove('is-loading'); els.compilerOutput.textContent=error.message||'请求失败'; setSubmitting(false); } } });
els.mobileTabs.forEach((button)=>button.addEventListener('click',()=>switchMobilePanel(button.dataset.panel)));
let dragActive=false; els.splitter.addEventListener('mousedown',()=>{ dragActive=true; document.body.style.cursor='col-resize'; }); document.addEventListener('mouseup',()=>{ dragActive=false; document.body.style.cursor=''; }); document.addEventListener('mousemove',(event)=>{ if(!dragActive||window.innerWidth<=980) return; const bounds=els.workspace.getBoundingClientRect(); const raw=((event.clientX-bounds.left)/bounds.width)*100; const clamped=Math.min(62,Math.max(28,raw)); els.workspace.style.gridTemplateColumns=`minmax(340px, ${clamped}%) 10px minmax(500px, 1fr)`; }); window.addEventListener('resize',()=>{ if(window.innerWidth>980){ els.problemPanel.classList.remove('is-active-mobile'); els.editorPanel.classList.remove('is-active-mobile'); } else if(!els.problemPanel.classList.contains('is-active-mobile')&&!els.editorPanel.classList.contains('is-active-mobile')) switchMobilePanel('problem'); }); window.addEventListener('beforeunload',()=>{ saveCode(state.currentProblemId,els.codeEditor.value); });
state.collapsedFolderIds = getCollapsedFolders();
applyFontSize(); updateHighlight(); startHeartbeat(); bootstrap().catch((error)=>{ els.problemTitle.textContent='加载失败'; els.problemDescription.textContent=error.message; });
