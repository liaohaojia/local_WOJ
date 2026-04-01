import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.request
from datetime import datetime
from pathlib import Path
from uuid import uuid4

ROOT = Path(r'D:\Apps\oj')
APP = ROOT / '.app'
DATA = APP / 'data'
SCRIPTS = APP / 'scripts'
PDF_PATH = ROOT / '数据结构教程  C++语言描述第2版学习与上机实验指导_15127550.PDF'
PDFTOPPM = Path(r'D:\latex\texlive\2025\bin\windows\pdftoppm.exe')
CSC = Path(r'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\Roslyn\csc.exe')
WINDOWS_WINMD = Path(r'C:\Program Files (x86)\Windows Kits\10\UnionMetadata\10.0.26100.0\Windows.winmd')
SYSTEM_RUNTIME = Path(r'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\System.Runtime.dll')
SYSTEM_RUNTIME_WINRT = Path(r'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\System.Runtime.WindowsRuntime.dll')
OCR_CS = SCRIPTS / 'windows_ocr_cli.cs'
OCR_EXE = SCRIPTS / 'windows_ocr_cli.exe'
BOOK_WORK = DATA / 'book_ingest'
LIBRARY_STORE = DATA / 'library_store.json'
START_SCRIPT = SCRIPTS / 'start_oj.ps1'
STOP_SCRIPT = SCRIPTS / 'stop_oj.ps1'
API_ENDPOINT = 'https://api.deepseek.com/chat/completions'
API_KEY_ENV = 'DEEPSEEK_API_KEY'
SYSTEM_PROMPT = (APP / 'prompts' / 'deepseek_oj_system_prompt.txt').read_text(encoding='utf-8')

CHAPTERS = [
    {
        'num': 1,
        'name': '绪论',
        'folder': '第一章 绪论',
        'sections': [
            ('alg', '算法设计题', 3, 4),
            ('basic', '基础实验题', 5, 6),
            ('app', '应用实验题', 7, 8),
        ],
    },
    {
        'num': 3,
        'name': '栈和队列',
        'folder': '第三章 栈和队列',
        'sections': [
            ('alg', '算法设计题', 63, 68),
            ('basic', '基础实验题', 69, 75),
            ('app', '应用实验题', 76, 87),
        ],
    },
    {
        'num': 4,
        'name': '串',
        'folder': '第四章 串',
        'sections': [
            ('alg', '算法设计题', 90, 94),
            ('basic', '基础实验题', 95, 104),
            ('app', '应用实验题', 105, 117),
        ],
    },
    {
        'num': 5,
        'name': '数组和稀疏矩阵',
        'folder': '第五章 数组和稀疏矩阵',
        'sections': [
            ('alg', '算法设计题', 120, 121),
            ('basic', '基础实验题', 122, 126),
            ('app', '应用实验题', 127, 133),
        ],
    },
    {
        'num': 6,
        'name': '递归',
        'folder': '第六章 递归',
        'sections': [
            ('alg', '算法设计题', 136, 139),
            ('basic', '基础实验题', 140, 141),
            ('app', '应用实验题', 142, 149),
        ],
    },
    {
        'num': 7,
        'name': '树和二叉树',
        'folder': '第七章 树和二叉树',
        'sections': [
            ('alg', '算法设计题', 155, 165),
            ('basic', '基础实验题', 166, 173),
            ('app', '应用实验题', 174, 190),
        ],
    },
    {
        'num': 8,
        'name': '图',
        'folder': '第八章 图',
        'sections': [
            ('alg', '算法设计题', 197, 208),
            ('basic', '基础实验题', 209, 222),
            ('app', '应用实验题', 223, 236),
        ],
    },
    {
        'num': 9,
        'name': '查找',
        'folder': '第九章 查找',
        'sections': [
            ('alg', '算法设计题', 246, 255),
            ('basic', '基础实验题', 256, 264),
            ('app', '应用实验题', 265, 273),
        ],
    },
    {
        'num': 10,
        'name': '排序',
        'folder': '第十章 排序',
        'sections': [
            ('alg', '算法设计题', 278, 285),
            ('basic', '基础实验题', 286, 295),
            ('app', '应用实验题', 296, 302),
        ],
    },
]

SUPPORTED_LANGUAGES = ['c', 'cpp', 'java', 'python']
SCREENSHOT_OCR_IMAGES = {
    3: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103315_663_21.jpg'),
    4: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103316_664_21.jpg'),
    5: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103318_665_21.jpg'),
    6: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103319_666_21.jpg'),
    7: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103320_667_21.jpg'),
    8: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103321_668_21.jpg'),
    9: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103322_669_21.jpg'),
    10: Path(r'C:\Users\lenovo\Pictures\Screenshots\微信图片_20260331103324_670_21.jpg'),
}
CURATED_SCREENSHOT_STATEMENTS = {
    3: [
        '给定一个字符串 str，设计一个算法，采用顺序栈判断 str 是否为形如“序列1@序列2”的合法字符串，其中序列2是序列1的逆序，并且 str 中恰好只有一个 @ 字符。',
        '假设有一个链栈 st，设计一个算法，出栈从栈顶开始的第 k 个结点。',
        '设计一个算法，利用顺序栈将一个十进制正整数 d 转换为 r（2<r<16）进制的数，要求 r 进制数采用字符串 string 表示。',
        '用于列车编组的铁路转轨网络是一种栈结构。设计一个算法，给定整数序列 a 表示输入端车皮编号顺序，用上述转轨栈对这些车皮重新编号，使奇数编号车皮都排在偶数编号车皮前面，并输出操作串 op 和最终结果串 ans。',
        '设计一个算法，利用一个顺序栈将一个循环队列中的所有元素倒过来，使队头变队尾、队尾变队头。',
        '对于给定的正整数 n（n>2），利用一个队列输出 n 阶杨辉三角形。',
        '有一个整数数组 a，设计一个算法，将所有偶数位的元素移动到所有奇数位元素的前面，要求它们的相对次序不变。',
        '设计一个循环队列 QUEUE<T>，用 data[0..MaxSize-1] 存放队列元素，用 front 和 rear 分别作为队头和队尾指针，并用 tag 标识队列可能空或可能满。要求设计队列的相关基本运算算法。',
    ],
    4: [
        '设计一个算法，计算一个仅包含字母字符的顺序串 s 中的最大字母出现的次数。',
        '设计一个算法，判断顺序串 s 是否为回文（即从前向后读和从后向前读结果相同）。',
        '设有一个顺序串 s，其字符仅由数字和小写字母组成。设计一个算法，将 s 中的所有数字字符放在前半部分，将所有小写字母字符放在后半部分，并给出算法的时间和空间复杂度。',
        '如果串中一个长度大于 1 的子串的全部字符相同，则称之为等值子串。设计一个算法，求顺序串 s 中长度最大的等值子串；如果不存在等值子串，则结果为空串。',
        '设计一个算法，删除一个链串 s 中所有非重叠的 "abc" 子串。',
        '假设字符串 s 采用链串存储，设计一个算法判断它是否为 "x@x" 形式的串，其中 x 是不含字符 @ 的任意串。',
        '假定采用带头结点的单链表保存单词，当两个单词有相同后缀时可共享相同后缀存储空间。设计一个算法，找出由 str1 和 str2 所指向两个链表共同后缀的起始位置。',
        '假设字符串 s 采用顺序串存储，设计一个基于 BF 的算法，在串 s 中查找子串 t 最后一次出现的位置。',
        '假设字符串 s 采用顺序串存储，设计一个基于 KMP 的算法，在串 s 中查找子串 t 最后一次出现的位置。',
    ],
    5: [
        '设计一个算法，将含有 n 个整数元素的数组 a[0..n-1] 循环右移 m 位，要求算法的空间复杂度为 O(1)。',
        '有一个含有 n 个整数元素的数组 a[0..n-1]，设计一个算法求其中最后一个最小元素的下标。',
        '设 a 是一个含有 n 个元素的 double 型数组，b 是一个含有 n 个元素且取值互不相同的整数数组，值域为 0..n-1。设计一个算法，按数组 b 指定的位置关系重排数组 a。',
        '设计一个算法，实现 m 行 n 列二维数组 a 的就地转置；当 m != n 时返回 false，否则返回 true。',
        '设计一个算法，求一个 m 行 n 列二维整型数组 a 的两条主对角线元素之和；当 m != n 时返回 false，否则返回 true。',
    ],
    6: [
        '假设一个字符串 s 采用 string 对象表示，设计一个递归算法逆置所有字符。',
        '假设一个字符串 s 采用 string 对象表示，设计一个递归算法在 s 中查找字符 c 的最后一个位置，找到后返回其位置，没有找到返回 -1。',
        '假设一个字符串 s 采用链串表示，设计一个递归算法求模式串 t 在 s 中重叠出现的次数。',
        '假设一个字符串 s 采用链串表示，设计一个递归算法求模式串 t 在 s 中不重叠出现的次数。',
        '对于含 n 个整数的数组 a[0..n-1]，按“分成前后两半分别求最大值再取较大者”的思路，给出求最大元素值的递归算法。',
        '设有一个不带表头结点的整数单链表 p，设计一个递归算法 getno(p,x) 查找第一个值为 x 的结点序号（首结点序号为 0），没有找到时返回 -1。',
        '设有一个不带表头结点的非空整数单链表 p，所有结点值互不相同。设计两个递归算法，分别返回单链表中的最大结点值和最小结点值。',
        '设有一个不带表头结点的整数单链表 p，设计一个递归算法 delx(p,x) 删除单链表 p 中第一个值为 x 的结点。',
        '设有一个不带表头结点的整数单链表 p，设计一个递归算法 delxall(p,x) 删除单链表 p 中所有值为 x 的结点。',
    ],
    7: [
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法计算一棵给定二叉树 bt 中的所有单分支结点个数。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。若二叉树 bt 的后序遍历序列为 a1,a2,...,an，设计一个算法按 an,...,a1 的次序输出各结点值。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法按从右到左的次序输出一棵二叉树 bt 中的所有叶子结点。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法判断两棵二叉树 bt1 和 bt2 是否相似。',
        '假设二叉树采用二叉链存储结构。设计一个算法判断一棵二叉树 bt 是否对称，所谓对称是指其左、右子树的结构对称。',
        '假设二叉树采用二叉链存储结构存储。设计一个算法将二叉树 bt1 复制到二叉树 bt2。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储，每个结点有一个双亲指针 parent，初始为空。设计一个算法将二叉树 bt 中所有结点的 parent 指针设置为正确的双亲。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法求二叉树 bt 的最小枝长，即根结点到最近叶子结点的路径长度。',
        '假设二叉树中的每个结点值为单个字符且结点值不同，采用二叉链存储结构存储。设计一个算法，利用任意结点在其子树中的相对层次为 1 的性质来求该结点的绝对层次。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。若二叉树 bt 中可能有多个值为 x 的结点，每个结点对应一个层次，设计一个算法求其中的最小层次。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法，采用先序遍历方法输出二叉树 bt 中所有结点的层次。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法，采用先序遍历方法求二叉树 bt 的宽度。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法，采用层次遍历方法求二叉树 bt 的宽度。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法，采用先序遍历方法求二叉树 bt 中值为 x 的结点的所有子孙，假设值为 x 的结点唯一。',
        '假设含有 n 个结点的二叉树中每个结点值为单个字符且不相同。设计一个算法，采用二叉树的层次遍历序列 level[] 和中序序列 in[] 构造其二叉链存储结构。',
        '假设二叉树中的每个结点值为单个字符，采用二叉链存储结构存储。设计一个算法，判断一棵二叉树 bt 是否为完全二叉树。',
    ],
    8: [
        '假设一个有向图采用邻接表 G 存储，设计一个算法求顶点 i 的所有入边邻接点。',
        '假设一个有向图采用邻接矩阵 g 存储，设计一个算法求顶点 i 的所有入边邻接点。',
        '假设一个有向图采用邻接表 G 存储，设计一个算法删除顶点 i 到 j 的一条边。',
        '假设无向图 G 采用邻接表存储，设计一个算法求其连通分量的个数。',
        '一个图 G 采用邻接矩阵作为存储结构，设计一个算法采用广度优先遍历判断顶点 i 到顶点 j 是否有路径。',
        '假设一个不带权连通图采用邻接表 G 存储，设计一个算法求距离顶点 v 的最短路径中最远的一个顶点。',
        '一个连通图采用邻接表作为存储结构，设计一个算法实现从顶点 u 出发的深度优先遍历的非递归过程。',
        '假设一个无向图采用邻接表 G 作为存储结构，设计一个算法判断其中是否存在经过顶点 v 的简单回路（环）。',
        '假设一个无向图采用邻接表 G 作为存储结构，设计一个算法在存在经过顶点 v 的简单回路时输出其中任意一条简单回路。',
        '假设一个无向图采用邻接表 G 作为存储结构，设计一个算法在存在经过顶点 v 的回路时输出所有这样的简单回路。',
        '假设一个图采用邻接表 G 作为存储结构，设计一个算法输出顶点 u 到 v 的不经过顶点 w 的所有简单路径。',
        '假设一棵二叉树采用二叉链 bt 存储，每个结点值为一个整数，设计一个算法输出从根结点到每个叶子结点的路径及其路径和。',
        '假设一棵二叉树采用二叉链 bt 存储，每个结点值为一个整数，设计一个算法输出从根结点到叶子结点的路径中所有路径和等于 sum 的路径。',
        '假设一棵哈夫曼树采用二叉链 bt 存储，结点中包含字符和权值。设计一个算法输出每个叶子结点对应字符的哈夫曼编码。',
        '假设一个带权图 G 采用邻接矩阵存储，设计一个算法采用狄克斯特拉算法思路求顶点 s 到顶点 t 的最短路径长度。',
        '假设一个有向图采用邻接表 G 存储，设计一个算法采用拓扑排序判断其中是否有回路。',
    ],
    9: [
        '有一个含有 n（n>1）个元素的整数数组 a，设计一个尽可能高效的算法求最大元素和最小元素。',
        '有一个含有 n（n>1）个元素的整数数组 a，设计一个尽可能高效的算法求最大元素和次大元素。',
        '设计一个折半查找算法，求成功查找到关键字为 k 的元素所需关键字比较次数。',
        '假设关键字有序表为整数，修改基本折半查找算法，给出在成功查找到关键字 k 时的查找序列。',
        '有一个递增整数序列 R 且所有整数不相同，设计一个高效算法判断是否存在某个整数 i 恰好存放在 R[i] 中。',
        '有一个递增整数序列 R，设计一个高效算法求其中整数 x 出现的次数。',
        '现有两个等长升序序列 A 和 B，设计一个在时间和空间两方面都尽可能高效的算法，找出两个序列的中位数，并说明复杂度。',
        '设计一个算法，递减输出一棵整数二叉排序树中所有结点的关键字。',
        '设计一个算法，求在一棵整数二叉排序树中成功找到关键字为 x 的结点的查找序列（查找路径）。',
        '设计一个算法，在给定的整数二叉排序树上找出任意两个不同结点 x 和 y 的最近公共祖先（LCA）。',
        '设计一个算法，递增输出一棵整数二叉排序树中所有关键字小于或等于 x 的序列。',
        '设计一个算法，输出一棵整数二叉排序树中前 m 小的结点序列。',
        '设计一个算法，求一棵非空整数二叉排序树中关键字为 x 的结点的层次（根结点层次为 1）。',
        '设计一个算法，求整数二叉排序树中值为 x 的结点的前驱结点 pre；若没有前驱结点，则置 pre=NULL。',
        '设计一个算法，求整数二叉排序树中值为 x 的结点的后继结点 post；若没有后继结点，则置 post=NULL。',
        '设计一个算法，在整数二叉排序树中查找第一个值大于 x 的结点。',
        '在哈希表（除留余数法 + 拉链法）HashTable2 类中添加 remove(k) 算法，用于删除关键字为 k 的元素。',
        '在哈希表（除留余数法 + 拉链法）HashTable2 类中添加 ASL1() 算法，求成功情况下的平均查找长度。',
    ],
    10: [
        '设计一个递增排序的直接插入算法：对待排序序列 R[0..n-1]，将无序区尾元素插入到有序区合适位置。',
        '设计一个折半插入算法将初始数据按从大到小递减排序，并要求在初始数据已按目标次序有序时移动元素次数为零。',
        '设计一个算法，对 R[low..high] 的部分元素采用冒泡排序方法实现递增排序。',
        '设计一个双向冒泡排序算法，即在排序过程中交替改变扫描方向。',
        '利用栈设计一个快速排序的非递归算法。',
        '利用队列设计一个快速排序的非递归算法。',
        '有一个含 n（n<100）个整数的无序序列 a，设计一个算法利用快速排序思想求前 k 个最大的元素。',
        '假设有 n 个整数关键字的元素存于顺序表 R 中，采用简单选择方法从中选出从小到大的前 m 个整数。',
        '设计一个算法，判断一个整数序列 a[0..n-1] 是否构成一个大根堆。',
        '有一个含 n（n<100）个整数的无序序列 R，设计一个算法按从小到大的顺序求前 k 个最大的元素。',
        '设 n 个学生元素用顺序表 R 存放，每个学生包含姓名和班号，班号取值为 0~5。设计一个时间复杂度为 O(n) 的算法将 R 中所有学生元素按班号递增排序。',
    ],
}


def log(message: str) -> None:
    print(message, flush=True)


def run(cmd, cwd=None, capture=True, check=True):
    result = subprocess.run(
        cmd,
        cwd=str(cwd) if cwd else None,
        text=True,
        encoding='utf-8',
        errors='replace',
        capture_output=capture,
    )
    if check and result.returncode != 0:
        raise RuntimeError(f'command failed: {cmd}\nstdout:\n{result.stdout}\nstderr:\n{result.stderr}')
    return result


def ensure_ocr_exe() -> None:
    needs_build = not OCR_EXE.exists() or OCR_CS.stat().st_mtime > OCR_EXE.stat().st_mtime
    if not needs_build:
        return
    log('Compiling windows_ocr_cli.exe ...')
    cmd = [
        str(CSC),
        '/nologo',
        '/t:exe',
        f'/out:{OCR_EXE}',
        f'/r:{WINDOWS_WINMD}',
        f'/r:{SYSTEM_RUNTIME}',
        f'/r:{SYSTEM_RUNTIME_WINRT}',
        str(OCR_CS),
    ]
    run(cmd, cwd=ROOT)


def render_section_pages(chapter_num: int, section_key: str, book_start: int, book_end: int) -> list[Path]:
    pdf_start = book_start + 9
    pdf_end = book_end + 9
    section_dir = BOOK_WORK / f'chapter_{chapter_num:02d}' / section_key
    pages_dir = section_dir / 'pages'
    pages_dir.mkdir(parents=True, exist_ok=True)
    expected = [pages_dir / f'page-{page:03d}.png' for page in range(pdf_start, pdf_end + 1)]
    if all(path.exists() for path in expected):
        return expected
    prefix = pages_dir / 'page'
    cmd = [
        str(PDFTOPPM),
        '-f', str(pdf_start),
        '-l', str(pdf_end),
        '-r', '220',
        '-png',
        str(PDF_PATH),
        str(prefix),
    ]
    run(cmd, cwd=ROOT)
    return expected


def ocr_image(path: Path) -> str:
    result = run([str(OCR_EXE), str(path)], cwd=ROOT)
    return result.stdout.strip()


def extract_section_text(chapter: dict, section: tuple[str, str, int, int]) -> Path:
    key, label, book_start, book_end = section
    section_dir = BOOK_WORK / f'chapter_{chapter["num"]:02d}' / key
    section_dir.mkdir(parents=True, exist_ok=True)
    text_path = section_dir / 'ocr.txt'
    if text_path.exists() and text_path.stat().st_size > 0:
        return text_path
    page_paths = render_section_pages(chapter['num'], key, book_start, book_end)
    chunks = []
    for page_path in page_paths:
        log(f'OCR {chapter["folder"]} {label} {page_path.name}')
        page_text = ocr_image(page_path)
        chunks.append(f'=== {page_path.name} ===\n{page_text}\n')
    merged = f'{chapter["folder"]} / {label}\n书中页码: {book_start}-{book_end}\n\n' + '\n'.join(chunks)
    text_path.write_text(merged, encoding='utf-8')
    return text_path


def build_prompt(chapter: dict, section_label: str, raw_text: str) -> str:
    return f'''你需要把一本《数据结构》实验指导书中的题目改写成可导入本地 OJ 的题目集合。

当前章节：{chapter['folder']}
当前题目组：{section_label}

下面给你的内容来自扫描版 PDF 的 OCR，通常同时包含：
1. 题目要求
2. 参考答案或算法思路

你的任务：
- 提取这一题目组中的所有实际题目
- 每道题都改写成适合 OJ 的标准题面
- 保留原题核心算法目标，不要偏题
- 如果原文没有明确输入输出格式，你要基于题意补全出合理、可判题、可编码的 stdin/stdout 版本
- 如果原文只有算法要求没有样例，你要补全合理样例和测试点
- 参考答案中的算法思想可以用于补全约束、提示和测试设计

输出要求：
- 只输出 JSON，不要输出 markdown
- 顶层格式必须是：{{"problems": [ ... ]}}
- 每个 problem 必须包含这些字段：
  - title: string
  - description: string
  - inputFormat: string
  - outputFormat: string
  - notes: string
  - tags: string[]
  - dataHints: string[]
  - restrictions: string[]
  - supportedLanguages: ["c","cpp","java","python"]
  - samples: [{{"title": string, "description": string, "input": string, "output": string}}, ...]
  - cases: [{{"name": string, "description": string, "points": int, "input": string, "expected": string}}, ...]
  - draftWarnings: string[]

补全标准：
- `samples` 尽量给 2 个代表性样例
- `cases` 至少给 4 个，尽量覆盖边界情况
- `tags` 要和题目主题相关，例如栈、队列、二叉树、图、查找、排序、递归 等
- `dataHints` 写出输入规模、编码方式、下标规则、图/树表示方式等
- `restrictions` 写出实现要求或复杂度提示
- `notes` 可以写对题意理解必要的补充说明；如果做了合理假设，也写在这里
- 如果 OCR 有明显缺损，但你仍能合理补全，请把不确定点写到 `draftWarnings`

重要：
- 不要输出“问答题”
- 只输出当前题目组里的可编程题目
- 如果同一题目在 OCR 中先出现题面、后出现答案，你需要合并理解后输出一题
- 输出内容必须可直接导入 OJ，不要留“待补全”空字段

OCR 原文如下：
{raw_text}
'''


def call_deepseek_raw(prompt: str) -> str:
    api_key = os.environ.get(API_KEY_ENV, '').strip()
    if not api_key:
        raise RuntimeError(f'missing env: {API_KEY_ENV}')
    payload = {
        'model': 'deepseek-chat',
        'temperature': 0.2,
        'max_tokens': 7000,
        'messages': [
            {'role': 'system', 'content': SYSTEM_PROMPT},
            {'role': 'user', 'content': prompt},
        ],
    }
    req = urllib.request.Request(
        API_ENDPOINT,
        data=json.dumps(payload, ensure_ascii=False).encode('utf-8'),
        headers={
            'Authorization': f'Bearer {api_key}',
            'Content-Type': 'application/json',
        },
        method='POST',
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        body = resp.read().decode('utf-8')
    data = json.loads(body)
    return data['choices'][0]['message']['content']


def parse_model_json(raw_text: str) -> dict:
    text = raw_text.strip()
    fenced = re.search(r'```json\s*(\{.*\})\s*```', text, flags=re.S)
    if fenced:
        text = fenced.group(1)
    else:
        generic = re.search(r'```\s*(\{.*\})\s*```', text, flags=re.S)
        if generic:
            text = generic.group(1)
        else:
            match = re.search(r'\{.*\}', text, flags=re.S)
            if not match:
                raise RuntimeError(f'no json object in response: {text[:500]}')
            text = match.group(0)
    return json.loads(text)


def build_fix_prompt(raw_response: str, error_message: str) -> str:
    return f'''Your previous reply was close to JSON, but it was not valid JSON.

Error:
{error_message}

Please fix it and return strictly valid JSON only.
Requirements:
- Output JSON only
- The top-level object must still be {"problems": [...]}
- Do not add explanations
- Do not use markdown code fences

Previous reply:
{raw_response}
'''


def normalize_problem(problem: dict, chapter_num: int, folder_name: str, index: int) -> dict:
    cases = problem.get('cases') or []
    if not cases and problem.get('samples'):
        for idx, sample in enumerate(problem['samples'], start=1):
            cases.append({
                'name': f'case{idx:02d}',
                'description': sample.get('description') or sample.get('title') or f'?? {idx}',
                'points': 1,
                'input': sample.get('input', ''),
                'expected': sample.get('output', ''),
            })
    samples = problem.get('samples') or []
    if not samples and cases:
        samples = [
            {
                'title': case.get('description') or case.get('name') or f'?? {idx}',
                'description': case.get('description') or case.get('name') or f'?? {idx}',
                'input': case.get('input', ''),
                'output': case.get('expected', ''),
            }
            for idx, case in enumerate(cases[:2], start=1)
        ]
    norm_cases = []
    for idx, case in enumerate(cases, start=1):
        norm_cases.append({
            'name': str(case.get('name') or f'case{idx:02d}'),
            'description': str(case.get('description') or case.get('name') or f'??? {idx}'),
            'points': int(case.get('points') or 1),
            'input': str(case.get('input') or ''),
            'expected': str(case.get('expected') or ''),
        })
    norm_samples = []
    for idx, sample in enumerate(samples[:2], start=1):
        norm_samples.append({
            'title': str(sample.get('title') or f'?? {idx}'),
            'description': str(sample.get('description') or sample.get('title') or f'?? {idx}'),
            'input': str(sample.get('input') or ''),
            'output': str(sample.get('output') or ''),
        })
    return {
        'code': f'C{chapter_num:02d}P{index:02d}',
        'title': str(problem.get('title') or f'{folder_name} ?? {index}').strip(),
        'timeLimit': '1000ms',
        'memoryLimit': '256MB',
        'description': str(problem.get('description') or '').strip(),
        'inputFormat': str(problem.get('inputFormat') or '').strip(),
        'outputFormat': str(problem.get('outputFormat') or '').strip(),
        'notes': str(problem.get('notes') or '').strip(),
        'tags': [str(x).strip() for x in (problem.get('tags') or []) if str(x).strip()],
        'dataHints': [str(x).strip() for x in (problem.get('dataHints') or []) if str(x).strip()],
        'restrictions': [str(x).strip() for x in (problem.get('restrictions') or []) if str(x).strip()],
        'supportedLanguages': SUPPORTED_LANGUAGES[:],
        'samples': norm_samples,
        'cases': norm_cases,
        'draftWarnings': [str(x).strip() for x in (problem.get('draftWarnings') or []) if str(x).strip()],
    }


def normalize_ocr_statement_text(raw_text: str) -> str:
    text = raw_text.replace('\r', '\n')
    text = re.sub(r'^===.*?===\s*$', ' ', text, flags=re.M)
    text = re.sub(r'书中页码:.*?$', ' ', text, flags=re.M)
    text = re.sub(r'据\s*结\s*构\s*教\s*程.*?实\s*验\s*指\s*导', ' ', text)
    text = re.sub(r'第\s*[一二三四五六七八九十0-9]+\s*章', ' ', text)
    text = re.sub(r'\s+', '', text)
    text = re.sub(r'===page-\d+\.png===', '', text, flags=re.I)
    text = re.sub(r'(?<!\d)1[^\dA-Za-z\u4e00-\u9fff]?([0-9])[\.．、，,·](?=(假设|设计|有一个|有一棵|利用|对于|一棵|一个))', r'1\1.', text)
    text = re.sub(r'([A-Za-z0-9）】])((?:1[0-9]|[2-9]|[1I１]))[\.．、，,·](?=(假设|设计|有一个|有一棵|利用|对于|一棵|一个))', r'\1 \2.', text)
    return text.strip()


def extract_problem_statements(raw_text: str) -> list[str]:
    text = normalize_ocr_statement_text(raw_text)
    end_match = re.search(r'算法设计题\s*参\s*考\s*答\s*案', text)
    prefix = text[:end_match.start()] if end_match else text
    start_index = prefix.rfind('算法设计题')
    if start_index < 0:
        return []

    section = prefix[start_index:]
    raw_matches = list(re.finditer(r'(?<!\d)(1[0-9]|[1I１]|[2-9])\s*[\.．、，,·]\s*(?!\d)', section))
    candidates = []
    for match in raw_matches:
        raw_num = match.group(1)
        number = 1 if raw_num in {'I', '１'} else int(raw_num)
        candidates.append((number, match.start(), match.end()))

    selected = []
    expected = 1
    search_from = 0
    while True:
        found = None
        for idx in range(search_from, len(candidates)):
            number, start, end = candidates[idx]
            if number == expected:
                found = (idx, start, end)
                break
        if found is None:
            break
        idx, start, end = found
        selected.append((expected, start, end))
        expected += 1
        search_from = idx + 1

    problems: list[str] = []
    for idx, (_, _, marker_end) in enumerate(selected):
        start = marker_end
        end = selected[idx + 1][1] if idx + 1 < len(selected) else len(section)
        body = section[start:end].strip(' ，,。;； ')
        if body:
            problems.append(body)
    return problems


def get_local_draft_source_text(chapter: dict, section_dir: Path, raw_text: str) -> str:
    screenshot_path = SCREENSHOT_OCR_IMAGES.get(chapter['num'])
    if screenshot_path and screenshot_path.exists():
        cache_path = section_dir / 'screenshot_ocr.txt'
        if cache_path.exists() and cache_path.stat().st_size > 0:
            return cache_path.read_text(encoding='utf-8')
        screenshot_text = ocr_image(screenshot_path)
        cache_path.write_text(screenshot_text, encoding='utf-8')
        return screenshot_text
    return raw_text


def guess_problem_title(statement: str, chapter_num: int, index: int) -> str:
    text = statement.strip()
    patterns = [
        r'设计(?:一个)?(?:递归)?算法[，,、 ]*(.*)',
        r'设(?:计)?一个算法[，,、 ]*(.*)',
        r'设(?:计)?两个算法[，,、 ]*(.*)',
        r'设计队列的相关基本运算算法',
    ]
    candidate = text
    for pattern in patterns:
        match = re.search(pattern, text)
        if match:
            candidate = match.group(1) if match.groups() else match.group(0)
            break

    candidate = re.split(r'[。]', candidate)[0]
    candidate = re.split(r'例如', candidate)[0]
    candidate = re.split(r'要求', candidate)[0]
    candidate = candidate.strip(' ，,。;； ')

    replacements = [
        (r'^利用', ''),
        (r'^采用', ''),
        (r'^假设', ''),
        (r'^对于', ''),
        (r'^给定', ''),
        (r'^有一个', ''),
        (r'^有一棵', ''),
        (r'^有一组', ''),
        (r'^有n个', ''),
        (r'^由', ''),
        (r'采用[^，,。]*存储结构存储', ''),
        (r'采用[^，,。]*存储', ''),
        (r'采用[^，,。]*表示', ''),
        (r'其中[^，,。]*', ''),
        (r'设[^，,。]*为', ''),
        (r'[stpqra]\[[^\]]+\]', ''),
        (r'[stpqra]\b', ''),
        (r'\s+', ''),
    ]
    for pattern, repl in replacements:
        candidate = re.sub(pattern, repl, candidate)
    candidate = candidate.strip('，,。;； ')

    if len(candidate) > 22:
        candidate = candidate[:22]
    if len(candidate) < 4:
        candidate = f'第{index}题'
    return candidate


def guess_tags_from_statement(chapter: dict, statement: str) -> list[str]:
    tags = [chapter['name'], '算法设计题']
    rules = [
        ('栈', '栈'),
        ('队列|循环队列', '队列'),
        ('串|字符串|子串|KMP|BF|回文', '串'),
        ('数组|矩阵|二维|转置|对角线', '数组'),
        ('递归', '递归'),
        ('链表|单链表|双链表|循环链表', '链表'),
        ('二叉树|哈夫曼|树', '树'),
        ('图|顶点|边|邻接', '图'),
        ('查找|折半|二叉排序树|BST|哈希', '查找'),
        ('排序|冒泡|插入|快速|堆', '排序'),
    ]
    for pattern, tag in rules:
        if re.search(pattern, statement):
            tags.append(tag)
    return list(dict.fromkeys(tags))


def default_notes_for_chapter(chapter_num: int) -> str:
    notes = {
        3: '原题来自栈和队列章节，当前保留算法目标，具体输入输出编码待按统一 OJ 规范进一步细化。',
        4: '原题来自串章节，当前保留算法目标，默认字符串均按一行输入处理，未在此稿中补测试点。',
        5: '原题来自数组和稀疏矩阵章节，矩阵类题目的具体输入编码待进一步统一。',
        6: '原题来自递归章节，当前重点保留递归目标，链表与字符串的输入编码待进一步细化。',
        7: '原题来自树和二叉树章节，树结构的输入表示尚未统一到可判题格式。',
        8: '原题来自图章节，图的输入表示尚未统一到唯一的 OJ 编码格式。',
        9: '原题来自查找章节，当前保留查找目标，判题数据与边界约束待补完。',
        10: '原题来自排序章节，当前保留排序/选择目标，测试点待后续补完。',
    }
    return notes.get(chapter_num, '当前为离线整理草稿。')


def build_local_draft_payload(chapter: dict, section_label: str, section_dir: Path, raw_text: str) -> dict:
    source_text = get_local_draft_source_text(chapter, section_dir, raw_text)
    statements = CURATED_SCREENSHOT_STATEMENTS.get(chapter['num']) or extract_problem_statements(source_text)
    problems = []
    for index, statement in enumerate(statements, start=1):
        title = guess_problem_title(statement, chapter['num'], index)
        problems.append({
            'title': title,
            'description': statement,
            'inputFormat': '当前为离线导入草稿，标准 OJ 输入格式待补充。',
            'outputFormat': '当前为离线导入草稿，标准 OJ 输出格式待补充。',
            'notes': default_notes_for_chapter(chapter['num']),
            'tags': guess_tags_from_statement(chapter, statement),
            'dataHints': [
                f'来源：{chapter["folder"]} / {section_label}',
                '题目已从 OCR 原文离线抽取，变量含义与数据表示请以书面题意为准。',
            ],
            'restrictions': [
                '当前版本未补测试点，仅用于题库整理与后续细化。',
            ],
            'supportedLanguages': SUPPORTED_LANGUAGES[:],
            'samples': [],
            'cases': [],
            'draftWarnings': [
                '当前为离线导入草稿：外部模型链路不可用，尚未补全标准 OJ 输入输出与测试点。',
                '请以书中原题意为准，后续可继续逐题细化为可判题版本。',
            ],
        })
    return {'problems': problems}


def format_bool(value: bool) -> str:
    return 'true' if value else 'false'


def format_seq(values) -> str:
    return ' '.join(str(v) for v in values)


def case_object(name: str, desc: str, input_text: str, expected: str) -> dict:
    return {
        'name': name,
        'description': desc,
        'points': 1,
        'input': input_text,
        'expected': expected,
    }


def judgeable_problem(chapter_num: int, index: int, title: str, description: str, input_format: str, output_format: str, tags: list[str], cases: list[dict], notes: str = '', data_hints: list[str] | None = None, restrictions: list[str] | None = None) -> dict:
    samples = [
        {
            'title': case['description'],
            'description': case['description'],
            'input': case['input'].rstrip('\n'),
            'output': case['expected'],
        }
        for case in cases[:2]
    ]
    return {
        'code': f'C{chapter_num:02d}P{index:02d}',
        'title': title,
        'timeLimit': '1000ms',
        'memoryLimit': '256MB',
        'description': description,
        'inputFormat': input_format,
        'outputFormat': output_format,
        'notes': notes,
        'tags': tags,
        'dataHints': data_hints or ['请按题面约定的数据表示解析输入。'],
        'restrictions': restrictions or [],
        'supportedLanguages': SUPPORTED_LANGUAGES[:],
        'samples': samples,
        'cases': cases,
        'draftWarnings': [],
    }


def build_judgeable_chapter_03(statements: list[str]) -> list[dict]:
    problems = []

    def valid_reverse_at(s: str) -> str:
        return format_bool(s.count('@') == 1 and s.split('@')[1] == s.split('@')[0][::-1])

    problems.append(judgeable_problem(
        3, 1, '逆序 @ 串判断', statements[0],
        '输入一行字符串 str。',
        '若 str 中恰好包含一个 @，且其右半部分等于左半部分的逆序，则输出 true；否则输出 false。',
        ['栈和队列', '栈', '字符串'],
        [
            case_object('case01', '合法字符串', 'abc@cba\n', valid_reverse_at('abc@cba')),
            case_object('case02', '不满足逆序', 'ab@ab\n', valid_reverse_at('ab@ab')),
            case_object('case03', '只有分隔符', '@\n', valid_reverse_at('@')),
        ],
    ))

    def pop_k_solver(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, k = map(int, lines[0].split())
        values = list(map(int, lines[1].split())) if n > 0 else []
        if k < 1 or k > len(values):
            return 'INVALID'
        removed = values[k - 1]
        remain = values[:k - 1] + values[k:]
        return f'{removed}\n{format_seq(remain)}'.rstrip()

    problems.append(judgeable_problem(
        3, 2, '链栈删除第 k 个结点', statements[1],
        '第一行输入 n 和 k。第二行输入 n 个整数，按“从栈顶到栈底”的顺序给出链栈中的元素。',
        '若 k 非法，输出 INVALID。否则第一行输出被删除的元素，第二行按“从栈顶到栈底”的顺序输出删除后的栈。',
        ['栈和队列', '栈', '链表'],
        [
            case_object('case01', '删除中间结点', '5 3\n9 7 5 3 1\n', pop_k_solver('5 3\n9 7 5 3 1\n')),
            case_object('case02', '删除栈顶', '4 1\n8 6 4 2\n', pop_k_solver('4 1\n8 6 4 2\n')),
            case_object('case03', '非法 k', '3 5\n1 2 3\n', pop_k_solver('3 5\n1 2 3\n')),
        ],
    ))

    def base_conv(text: str) -> str:
        d, r = map(int, text.strip().split())
        chars = '0123456789ABCDEF'
        if d == 0:
            return '0'
        out = []
        while d > 0:
            out.append(chars[d % r])
            d //= r
        return ''.join(reversed(out))

    problems.append(judgeable_problem(
        3, 3, '十进制转 r 进制', statements[2],
        '输入两个整数 d 和 r，表示一个十进制非负整数和目标进制（2<r<16）。',
        '输出 d 的 r 进制表示，使用大写字母 A~F 表示 10~15。',
        ['栈和队列', '栈', '进制转换'],
        [
            case_object('case01', '转十六进制', '255 16\n', base_conv('255 16')),
            case_object('case02', '转二进制', '13 2\n', base_conv('13 2')),
            case_object('case03', '零', '0 8\n', base_conv('0 8')),
        ],
    ))

    def rail_solver(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        st = []
        ops = []
        out = []
        for x in arr:
            st.append(x)
            ops.append(f'push {x}')
            if x % 2 == 0:
                y = st.pop()
                ops.append(f'pop {y}')
                out.append(y)
        while st:
            y = st.pop()
            ops.append(f'pop {y}')
            out.append(y)
        return '\n'.join(ops + ['RESULT', format_seq(out)])

    problems.append(judgeable_problem(
        3, 4, '转轨栈奇偶重排', statements[3],
        '第一行输入 n。第二行输入 n 个整数，表示输入端车皮编号顺序。',
        '先按既定策略输出所有操作，每行一种操作：push x 或 pop x。最后输出一行 RESULT，下一行输出最终重排后的车皮编号序列。',
        ['栈和队列', '栈', '模拟'],
        [
            case_object('case01', '教材示例型', '4\n1 2 3 4\n', rail_solver('4\n1 2 3 4\n')),
            case_object('case02', '奇偶混合', '5\n6 1 4 3 2\n', rail_solver('5\n6 1 4 3 2\n')),
        ],
    ))

    def reverse_queue(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        return format_seq(reversed(arr))

    problems.append(judgeable_problem(
        3, 5, '循环队列逆置', statements[4],
        '第一行输入 n。第二行输入 n 个整数，按当前队头到队尾的顺序给出循环队列中的元素。',
        '输出逆置后的队列元素，仍按新的队头到队尾顺序输出。',
        ['栈和队列', '栈', '队列'],
        [
            case_object('case01', '常规逆置', '5\n1 2 3 4 5\n', reverse_queue('5\n1 2 3 4 5\n')),
            case_object('case02', '单元素', '1\n9\n', reverse_queue('1\n9\n')),
        ],
    ))

    def pascal_solver(text: str) -> str:
        n = int(text.strip())
        rows = []
        row = [1]
        for _ in range(n):
            rows.append(format_seq(row))
            row = [1] + [row[i] + row[i + 1] for i in range(len(row) - 1)] + [1]
        return '\n'.join(rows)

    problems.append(judgeable_problem(
        3, 6, '队列输出杨辉三角', statements[5],
        '输入一个整数 n（n>0）。',
        '输出 n 行杨辉三角形，第 i 行输出 i 个整数，使用单个空格分隔。',
        ['栈和队列', '队列', '杨辉三角'],
        [
            case_object('case01', '四阶', '4\n', pascal_solver('4\n')),
            case_object('case02', '五阶', '5\n', pascal_solver('5\n')),
        ],
    ))

    def even_pos_front(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        even_pos = [arr[i] for i in range(1, len(arr), 2)]
        odd_pos = [arr[i] for i in range(0, len(arr), 2)]
        return format_seq(even_pos + odd_pos)

    problems.append(judgeable_problem(
        3, 7, '偶数位元素前移', statements[6],
        '第一行输入 n。第二行输入 n 个整数。位置按 1 开始编号。',
        '将原数组中所有偶数位元素按原相对次序放在前面，再接上所有奇数位元素，输出重排后的序列。',
        ['栈和队列', '队列', '稳定重排'],
        [
            case_object('case01', '教材示例型', '8\n1 2 3 4 5 6 7 8\n', even_pos_front('8\n1 2 3 4 5 6 7 8\n')),
            case_object('case02', '奇数长度', '5\n9 8 7 6 5\n', even_pos_front('5\n9 8 7 6 5\n')),
        ],
    ))

    def queue_ops(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines() if line.strip()]
        max_size = int(lines[0])
        q = []
        out = []
        for cmd in lines[2:]:
            parts = cmd.split()
            op = parts[0]
            if op == 'push':
                x = int(parts[1])
                if len(q) >= max_size:
                    out.append('FULL')
                else:
                    q.append(x)
                    out.append('OK')
            elif op == 'pop':
                if not q:
                    out.append('EMPTY')
                else:
                    out.append(str(q.pop(0)))
            elif op == 'front':
                out.append(str(q[0]) if q else 'EMPTY')
            elif op == 'empty':
                out.append(format_bool(len(q) == 0))
            elif op == 'full':
                out.append(format_bool(len(q) == max_size))
        out.append('QUEUE')
        out.append(format_seq(q))
        return '\n'.join(out).rstrip()

    problems.append(judgeable_problem(
        3, 8, '循环队列基本运算', statements[7],
        '第一行输入 MaxSize。第二行输入操作数 q。之后 q 行每行一种操作：push x / pop / front / empty / full。',
        '对每个操作输出一行结果。push 成功输出 OK，失败输出 FULL；pop 输出出队元素或 EMPTY；front 输出队头元素或 EMPTY；empty/full 输出 true 或 false。最后输出一行 QUEUE，下一行输出最终队列内容。',
        ['栈和队列', '队列', '模拟'],
        [
            case_object('case01', '混合操作', '3\n8\npush 1\npush 2\nfront\nfull\npush 3\npush 4\npop\nempty\n', queue_ops('3\n8\npush 1\npush 2\nfront\nfull\npush 3\npush 4\npop\nempty\n')),
            case_object('case02', '空队列访问', '2\n5\npop\nfront\nempty\npush 9\nfull\n', queue_ops('2\n5\npop\nfront\nempty\npush 9\nfull\n')),
        ],
    ))

    return problems


def build_judgeable_chapter_04(statements: list[str]) -> list[dict]:
    problems = []

    def max_char_count(text: str) -> str:
        s = text.strip()
        return str(sum(1 for ch in s if ch == max(s)) if s else 0)

    problems.append(judgeable_problem(
        4, 1, '最大字母出现次数', statements[0],
        '输入一行仅包含字母字符的字符串 s。',
        '输出字典序最大的字符在字符串中出现的次数。',
        ['串', '统计'],
        [
            case_object('case01', '最大字符重复', 'abzazzz\n', max_char_count('abzazzz\n')),
            case_object('case02', '单个最大字符', 'datastructure\n', max_char_count('datastructure\n')),
        ],
    ))

    def palindrome(text: str) -> str:
        s = text.strip()
        return format_bool(s == s[::-1])

    problems.append(judgeable_problem(
        4, 2, '回文串判断', statements[1],
        '输入一行字符串 s。',
        '若 s 为回文串则输出 true，否则输出 false。',
        ['串', '回文'],
        [
            case_object('case01', '是回文', 'level\n', palindrome('level\n')),
            case_object('case02', '不是回文', 'abca\n', palindrome('abca\n')),
        ],
    ))

    def digits_first(text: str) -> str:
        s = text.strip()
        digits = ''.join(ch for ch in s if ch.isdigit())
        letters = ''.join(ch for ch in s if ch.islower())
        return digits + letters

    problems.append(judgeable_problem(
        4, 3, '数字字符前移', statements[2],
        '输入一行仅由数字字符和小写字母组成的字符串 s。',
        '输出一个重排后的字符串：所有数字字符在前，所有小写字母在后，并保持两类字符各自原有相对次序不变。',
        ['串', '稳定重排'],
        [
            case_object('case01', '数字字母混合', 'a1b23c\n', digits_first('a1b23c\n')),
            case_object('case02', '只有字母', 'abcde\n', digits_first('abcde\n')),
        ],
    ))

    def longest_equal_substr(text: str) -> str:
        s = text.strip()
        best = ''
        i = 0
        while i < len(s):
            j = i
            while j < len(s) and s[j] == s[i]:
                j += 1
            if j - i > len(best) and j - i > 1:
                best = s[i:j]
            i = j
        return best

    problems.append(judgeable_problem(
        4, 4, '最长等值子串', statements[3],
        '输入一行字符串 s。',
        '输出 s 中长度最大的等值子串；若不存在长度大于 1 的等值子串，则输出空行。',
        ['串', '子串'],
        [
            case_object('case01', '存在最长等值子串', 'abbcccddddcc\n', longest_equal_substr('abbcccddddcc\n')),
            case_object('case02', '不存在等值子串', 'abcd\n', longest_equal_substr('abcd\n')),
        ],
    ))

    def del_abc(text: str) -> str:
        s = text.strip()
        out = []
        i = 0
        while i < len(s):
            if s.startswith('abc', i):
                i += 3
            else:
                out.append(s[i])
                i += 1
        return ''.join(out)

    problems.append(judgeable_problem(
        4, 5, '删除非重叠 abc 子串', statements[4],
        '输入一行字符串 s。',
        '删除所有非重叠的 "abc" 子串后输出结果字符串。',
        ['串', '删除'],
        [
            case_object('case01', '教材示例型', 'aabcabcd\n', del_abc('aabcabcd\n')),
            case_object('case02', '多个独立子串', 'abcxabcabc\n', del_abc('abcxabcabc\n')),
        ],
    ))

    problems.append(judgeable_problem(
        4, 6, 'x@x 串判断', statements[5],
        '输入一行字符串 s。',
        '若 s 形如 x@x，其中 x 中不含 @ 且左右两侧完全相同，则输出 true，否则输出 false。',
        ['串', '判断'],
        [
            case_object('case01', '合法', 'ab@ab\n', format_bool(True)),
            case_object('case02', '非法', 'abab\n', format_bool(False)),
            case_object('case03', '左右不同', 'ab@ba\n', format_bool(False)),
        ],
    ))

    def common_suffix(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        s1, s2 = lines[0], lines[1]
        l = 0
        while l < min(len(s1), len(s2)) and s1[-1 - l] == s2[-1 - l]:
            l += 1
        if l == 0:
            return '-1 -1 0'
        return f'{len(s1) - l} {len(s2) - l} {l}'

    problems.append(judgeable_problem(
        4, 7, '共同后缀起始位置', statements[6],
        '输入两行字符串 str1 和 str2。',
        '输出三个整数：共同后缀在 str1 中的起始下标、在 str2 中的起始下标以及共同后缀长度。若没有共同后缀，输出 -1 -1 0。下标从 0 开始。',
        ['串', '链表', '后缀'],
        [
            case_object('case01', '存在共同后缀', 'loading\nbeing\n', common_suffix('loading\nbeing\n')),
            case_object('case02', '没有共同后缀', 'abc\nxyz\n', common_suffix('abc\nxyz\n')),
        ],
    ))

    def last_find(text: str) -> str:
        lines = [line.rstrip('\n') for line in text.splitlines()]
        s = lines[0]
        t = lines[1]
        return str(s.rfind(t))

    problems.append(judgeable_problem(
        4, 8, 'BF 最后一次匹配位置', statements[7],
        '输入两行字符串 s 和 t。',
        '输出子串 t 在 s 中最后一次出现的 0 基下标；若不存在，输出 -1。',
        ['串', 'BF', '匹配'],
        [
            case_object('case01', '有多次匹配', 'abcdabcd\nabc\n', last_find('abcdabcd\nabc\n')),
            case_object('case02', '重叠匹配', 'aaaaa\naaa\n', last_find('aaaaa\naaa\n')),
        ],
    ))

    problems.append(judgeable_problem(
        4, 9, 'KMP 最后一次匹配位置', statements[8],
        '输入两行字符串 s 和 t。',
        '输出子串 t 在 s 中最后一次出现的 0 基下标；若不存在，输出 -1。',
        ['串', 'KMP', '匹配'],
        [
            case_object('case01', '有多次匹配', 'abcdabcd\nabc\n', last_find('abcdabcd\nabc\n')),
            case_object('case02', '重叠匹配', 'aaaaa\naaa\n', last_find('aaaaa\naaa\n')),
        ],
    ))

    return problems


def build_judgeable_chapter_05(statements: list[str]) -> list[dict]:
    problems = []

    def rotate_right(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, m = map(int, lines[0].split())
        arr = list(map(int, lines[1].split())) if n > 0 else []
        if n == 0:
            return ''
        m %= n
        return format_seq(arr[-m:] + arr[:-m]) if m else format_seq(arr)

    problems.append(judgeable_problem(
        5, 1, '数组循环右移', statements[0],
        '第一行输入 n 和 m。第二行输入 n 个整数。',
        '输出循环右移 m 位后的数组。',
        ['数组', '循环移位'],
        [
            case_object('case01', '常规右移', '5 2\n1 2 3 4 5\n', rotate_right('5 2\n1 2 3 4 5\n')),
            case_object('case02', 'm 大于 n', '4 6\n9 8 7 6\n', rotate_right('4 6\n9 8 7 6\n')),
        ],
    ))

    def last_min_index(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        mn = min(arr)
        return str(max(i for i, v in enumerate(arr) if v == mn))

    problems.append(judgeable_problem(
        5, 2, '最后一个最小元素下标', statements[1],
        '第一行输入 n。第二行输入 n 个整数。',
        '输出最后一个最小元素的 0 基下标。',
        ['数组', '查找'],
        [
            case_object('case01', '最小值重复出现', '6\n3 1 4 1 5 1\n', last_min_index('6\n3 1 4 1 5 1\n')),
            case_object('case02', '最小值唯一', '4\n9 7 8 6\n', last_min_index('4\n9 7 8 6\n')),
        ],
    ))

    def permute_by_b(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        a = lines[1].split() if n > 0 else []
        b = list(map(int, lines[2].split())) if n > 0 else []
        return format_seq(a[idx] for idx in b)

    problems.append(judgeable_problem(
        5, 3, '按数组 b 重排数组 a', statements[2],
        '第一行输入 n。第二行输入 n 个数，表示数组 a。第三行输入 n 个整数，表示数组 b，其中 b[i] 为新数组第 i 个位置对应的原下标。',
        '输出按 b 指定顺序重排后的数组 a。',
        ['数组', '置换'],
        [
            case_object('case01', '教材示例型', '5\n1 2 3 4 5\n2 3 4 1 0\n', permute_by_b('5\n1 2 3 4 5\n2 3 4 1 0\n')),
            case_object('case02', '局部交换', '4\n10 20 30 40\n1 0 3 2\n', permute_by_b('4\n10 20 30 40\n1 0 3 2\n')),
        ],
    ))

    def transpose_square(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        m, n = map(int, lines[0].split())
        rows = [list(map(int, line.split())) for line in lines[1:1 + m]]
        if m != n:
            return 'false'
        transposed = ['true'] + [format_seq(rows[j][i] for j in range(m)) for i in range(n)]
        return '\n'.join(transposed)

    problems.append(judgeable_problem(
        5, 4, '方阵就地转置', statements[3],
        '第一行输入 m 和 n。接下来 m 行，每行输入 n 个整数，表示矩阵 a。',
        '若 m != n，输出 false。否则第一行输出 true，接着输出转置后的矩阵。',
        ['数组', '矩阵', '转置'],
        [
            case_object('case01', '3x3 方阵', '3 3\n1 2 3\n4 5 6\n7 8 9\n', transpose_square('3 3\n1 2 3\n4 5 6\n7 8 9\n')),
            case_object('case02', '非方阵', '2 3\n1 2 3\n4 5 6\n', transpose_square('2 3\n1 2 3\n4 5 6\n')),
        ],
    ))

    def diag_sum(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        m, n = map(int, lines[0].split())
        rows = [list(map(int, line.split())) for line in lines[1:1 + m]]
        if m != n:
            return 'false'
        total = sum(rows[i][i] + rows[i][n - 1 - i] for i in range(n))
        if n % 2 == 1:
            total -= rows[n // 2][n // 2]
        return f'true\n{total}'

    problems.append(judgeable_problem(
        5, 5, '两条主对角线元素和', statements[4],
        '第一行输入 m 和 n。接下来 m 行，每行输入 n 个整数，表示矩阵 a。',
        '若 m != n，输出 false。否则第一行输出 true，第二行输出两条主对角线元素之和（中心元素只计一次）。',
        ['数组', '矩阵', '对角线'],
        [
            case_object('case01', '3x3 方阵', '3 3\n1 2 3\n4 5 6\n7 8 9\n', diag_sum('3 3\n1 2 3\n4 5 6\n7 8 9\n')),
            case_object('case02', '非方阵', '2 3\n1 2 3\n4 5 6\n', diag_sum('2 3\n1 2 3\n4 5 6\n')),
        ],
    ))

    return problems


def build_judgeable_chapter_06(statements: list[str]) -> list[dict]:
    problems = []

    problems.append(judgeable_problem(
        6, 1, '递归逆置字符串', statements[0],
        '输入一行字符串 s。',
        '输出逆置后的字符串。',
        ['递归', '字符串'],
        [
            case_object('case01', '普通字符串', 'recursion\n', 'noisrucer'),
            case_object('case02', '回文串', 'level\n', 'level'),
        ],
    ))

    def last_char_pos(text: str) -> str:
        lines = [line.rstrip('\n') for line in text.splitlines()]
        s, c = lines[0], lines[1]
        return str(s.rfind(c))

    problems.append(judgeable_problem(
        6, 2, '递归查找最后位置', statements[1],
        '第一行输入字符串 s。第二行输入待查找字符 c。',
        '输出字符 c 在 s 中最后一次出现的 0 基下标；若不存在，输出 -1。',
        ['递归', '字符串', '查找'],
        [
            case_object('case01', '字符存在', 'bananas\na\n', last_char_pos('bananas\na\n')),
            case_object('case02', '字符不存在', 'hello\nz\n', last_char_pos('hello\nz\n')),
        ],
    ))

    def overlap_count(text: str, overlap: bool) -> str:
        lines = [line.rstrip('\n') for line in text.splitlines()]
        s, t = lines[0], lines[1]
        count = 0
        i = 0
        while True:
            pos = s.find(t, i)
            if pos < 0:
                break
            count += 1
            i = pos + (1 if overlap else len(t))
        return str(count)

    problems.append(judgeable_problem(
        6, 3, '递归统计重叠出现次数', statements[2],
        '输入两行字符串 s 和 t。',
        '输出 t 在 s 中重叠出现的次数。',
        ['递归', '字符串', '匹配'],
        [
            case_object('case01', '教材示例型', 'aababad\naba\n', overlap_count('aababad\naba\n', True)),
            case_object('case02', '完全重叠', 'aaaaa\naa\n', overlap_count('aaaaa\naa\n', True)),
        ],
    ))

    problems.append(judgeable_problem(
        6, 4, '递归统计非重叠出现次数', statements[3],
        '输入两行字符串 s 和 t。',
        '输出 t 在 s 中不重叠出现的次数。',
        ['递归', '字符串', '匹配'],
        [
            case_object('case01', '教材示例型', 'aababad\naba\n', overlap_count('aababad\naba\n', False)),
            case_object('case02', '完全重叠', 'aaaaa\naa\n', overlap_count('aaaaa\naa\n', False)),
        ],
    ))

    def max_of_array(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        return str(max(arr))

    problems.append(judgeable_problem(
        6, 5, '递归求数组最大值', statements[4],
        '第一行输入 n。第二行输入 n 个整数。',
        '输出数组最大值。',
        ['递归', '数组'],
        [
            case_object('case01', '正负混合', '6\n3 -1 7 2 9 0\n', max_of_array('6\n3 -1 7 2 9 0\n')),
            case_object('case02', '单元素', '1\n42\n', max_of_array('1\n42\n')),
        ],
    ))

    def getno(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, x = map(int, lines[0].split())
        arr = list(map(int, lines[1].split())) if n > 0 else []
        return str(arr.index(x) if x in arr else -1)

    problems.append(judgeable_problem(
        6, 6, '递归查找链表首个值的位置', statements[5],
        '第一行输入 n 和 x。第二行输入 n 个整数，按链表从头到尾顺序给出。',
        '输出第一个值为 x 的结点序号（从 0 开始）；若不存在，输出 -1。',
        ['递归', '链表', '查找'],
        [
            case_object('case01', '存在目标值', '5 7\n3 7 5 7 9\n', getno('5 7\n3 7 5 7 9\n')),
            case_object('case02', '不存在目标值', '4 8\n1 2 3 4\n', getno('4 8\n1 2 3 4\n')),
        ],
    ))

    def maxmin_list(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        return f'{max(arr)} {min(arr)}'

    problems.append(judgeable_problem(
        6, 7, '递归求链表最大值和最小值', statements[6],
        '第一行输入 n。第二行输入 n 个互不相同的整数，按链表从头到尾顺序给出。',
        '输出两个整数：链表最大值和最小值。',
        ['递归', '链表'],
        [
            case_object('case01', '常规情况', '5\n8 3 11 -2 6\n', maxmin_list('5\n8 3 11 -2 6\n')),
            case_object('case02', '单元素', '1\n7\n', maxmin_list('1\n7\n')),
        ],
    ))

    def del_first_x(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, x = map(int, lines[0].split())
        arr = list(map(int, lines[1].split())) if n > 0 else []
        if x in arr:
            arr.pop(arr.index(x))
        return format_seq(arr)

    problems.append(judgeable_problem(
        6, 8, '递归删除首个值为 x 的结点', statements[7],
        '第一行输入 n 和 x。第二行输入 n 个整数，按链表从头到尾顺序给出。',
        '删除第一个值为 x 的结点后，按头到尾顺序输出链表；若删除后为空，输出空行。',
        ['递归', '链表', '删除'],
        [
            case_object('case01', '删除中间结点', '5 3\n1 3 3 4 5\n', del_first_x('5 3\n1 3 3 4 5\n')),
            case_object('case02', '值不存在', '4 9\n1 2 3 4\n', del_first_x('4 9\n1 2 3 4\n')),
        ],
    ))

    def del_all_x(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, x = map(int, lines[0].split())
        arr = list(map(int, lines[1].split())) if n > 0 else []
        arr = [v for v in arr if v != x]
        return format_seq(arr)

    problems.append(judgeable_problem(
        6, 9, '递归删除所有值为 x 的结点', statements[8],
        '第一行输入 n 和 x。第二行输入 n 个整数，按链表从头到尾顺序给出。',
        '删除所有值为 x 的结点后，按头到尾顺序输出链表；若删除后为空，输出空行。',
        ['递归', '链表', '删除'],
        [
            case_object('case01', '删除多个结点', '6 2\n2 1 2 3 2 4\n', del_all_x('6 2\n2 1 2 3 2 4\n')),
            case_object('case02', '全部删除', '3 5\n5 5 5\n', del_all_x('3 5\n5 5 5\n')),
        ],
    ))

    return problems


def build_judgeable_chapter_10(statements: list[str]) -> list[dict]:
    problems = []

    def sort_asc_from_input(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        return format_seq(sorted(arr))

    def sort_desc(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split())) if n > 0 else []
        return format_seq(sorted(arr, reverse=True))

    def sort_subrange(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, low, high = map(int, lines[0].split())
        arr = list(map(int, lines[1].split()))
        arr[low:high + 1] = sorted(arr[low:high + 1])
        return format_seq(arr)

    def top_k_desc(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, k = map(int, lines[0].split())
        arr = list(map(int, lines[1].split()))
        return format_seq(sorted(arr, reverse=True)[:k])

    def top_k_asc(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, k = map(int, lines[0].split())
        arr = list(map(int, lines[1].split()))
        return format_seq(sorted(arr, reverse=True)[:k][::-1])

    def first_m_small(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n, m = map(int, lines[0].split())
        arr = list(map(int, lines[1].split()))
        return format_seq(sorted(arr)[:m])

    def is_max_heap(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split()))
        ok = True
        for i in range(n):
            l = 2 * i + 1
            r = 2 * i + 2
            if l < n and arr[l] > arr[i]:
                ok = False
            if r < n and arr[r] > arr[i]:
                ok = False
        return format_bool(ok)

    def class_sort(text: str) -> str:
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        items = []
        for i in range(1, n + 1):
            name, cls = lines[i].split()
            items.append((name, int(cls), i))
        items.sort(key=lambda x: (x[1], x[2]))
        return '\n'.join(f'{name} {cls}' for name, cls, _ in items)

    chapter_tags = ['排序']
    problems.append(judgeable_problem(10, 1, '直接插入排序', statements[0], '第一行输入 n。第二行输入 n 个整数。', '输出按递增顺序排序后的结果。', chapter_tags + ['插入排序'], [case_object('case01', '乱序数组', '6\n5 2 4 6 1 3\n', sort_asc_from_input('6\n5 2 4 6 1 3\n')), case_object('case02', '已排序数组', '5\n1 2 3 4 5\n', sort_asc_from_input('5\n1 2 3 4 5\n'))]))
    problems.append(judgeable_problem(10, 2, '折半插入递减排序', statements[1], '第一行输入 n。第二行输入 n 个整数。', '输出按递减顺序排序后的结果。', chapter_tags + ['插入排序'], [case_object('case01', '乱序数组', '6\n5 2 4 6 1 3\n', sort_desc('6\n5 2 4 6 1 3\n')), case_object('case02', '已递减数组', '5\n9 7 5 3 1\n', sort_desc('5\n9 7 5 3 1\n'))]))
    problems.append(judgeable_problem(10, 3, '区间冒泡排序', statements[2], '第一行输入 n、low、high。第二行输入 n 个整数。', '仅对下标区间 [low, high] 进行递增排序后输出整个数组。', chapter_tags + ['冒泡排序'], [case_object('case01', '排序中间区间', '7 1 5\n9 5 4 3 2 1 8\n', sort_subrange('7 1 5\n9 5 4 3 2 1 8\n')), case_object('case02', '排序整个数组', '5 0 4\n4 1 3 5 2\n', sort_subrange('5 0 4\n4 1 3 5 2\n'))]))
    problems.append(judgeable_problem(10, 4, '双向冒泡排序', statements[3], '第一行输入 n。第二行输入 n 个整数。', '输出按递增顺序排序后的结果。', chapter_tags + ['冒泡排序'], [case_object('case01', '乱序数组', '6\n4 2 5 1 6 3\n', sort_asc_from_input('6\n4 2 5 1 6 3\n')), case_object('case02', '含重复元素', '6\n3 1 2 3 2 1\n', sort_asc_from_input('6\n3 1 2 3 2 1\n'))]))
    problems.append(judgeable_problem(10, 5, '栈实现非递归快速排序', statements[4], '第一行输入 n。第二行输入 n 个整数。', '输出按递增顺序排序后的结果。', chapter_tags + ['快速排序'], [case_object('case01', '常规情况', '6\n5 1 6 2 4 3\n', sort_asc_from_input('6\n5 1 6 2 4 3\n')), case_object('case02', '逆序数组', '5\n5 4 3 2 1\n', sort_asc_from_input('5\n5 4 3 2 1\n'))]))
    problems.append(judgeable_problem(10, 6, '队列实现非递归快速排序', statements[5], '第一行输入 n。第二行输入 n 个整数。', '输出按递增顺序排序后的结果。', chapter_tags + ['快速排序'], [case_object('case01', '常规情况', '6\n5 1 6 2 4 3\n', sort_asc_from_input('6\n5 1 6 2 4 3\n')), case_object('case02', '含重复元素', '6\n4 2 4 1 3 1\n', sort_asc_from_input('6\n4 2 4 1 3 1\n'))]))
    problems.append(judgeable_problem(10, 7, '求前 k 个最大元素', statements[6], '第一行输入 n 和 k。第二行输入 n 个整数。', '输出前 k 个最大的元素，按从大到小顺序输出。', chapter_tags + ['选择'], [case_object('case01', '常规情况', '8 3\n5 1 9 2 7 6 3 8\n', top_k_desc('8 3\n5 1 9 2 7 6 3 8\n')), case_object('case02', 'k 等于 1', '5 1\n4 2 9 1 6\n', top_k_desc('5 1\n4 2 9 1 6\n'))]))
    problems.append(judgeable_problem(10, 8, '求前 m 个最小元素', statements[7], '第一行输入 n 和 m。第二行输入 n 个整数。', '输出从小到大的前 m 个最小元素。', chapter_tags + ['选择'], [case_object('case01', '常规情况', '8 4\n5 1 9 2 7 6 3 8\n', first_m_small('8 4\n5 1 9 2 7 6 3 8\n')), case_object('case02', 'm 等于 n', '4 4\n4 3 2 1\n', first_m_small('4 4\n4 3 2 1\n'))]))
    problems.append(judgeable_problem(10, 9, '判断大根堆', statements[8], '第一行输入 n。第二行输入 n 个整数。', '若该序列按完全二叉树层次顺序存放时构成大根堆，输出 true，否则输出 false。', chapter_tags + ['堆'], [case_object('case01', '是大根堆', '7\n9 7 8 3 4 2 1\n', is_max_heap('7\n9 7 8 3 4 2 1\n')), case_object('case02', '不是大根堆', '7\n9 10 8 3 4 2 1\n', is_max_heap('7\n9 10 8 3 4 2 1\n'))]))
    problems.append(judgeable_problem(10, 10, '按升序输出前 k 个最大元素', statements[9], '第一行输入 n 和 k。第二行输入 n 个整数。', '输出前 k 个最大的元素，按从小到大顺序输出。', chapter_tags + ['堆'], [case_object('case01', '常规情况', '8 3\n5 1 9 2 7 6 3 8\n', top_k_asc('8 3\n5 1 9 2 7 6 3 8\n')), case_object('case02', 'k 等于 2', '6 2\n4 2 10 8 1 9\n', top_k_asc('6 2\n4 2 10 8 1 9\n'))]))
    problems.append(judgeable_problem(10, 11, '按班号递增排序学生', statements[10], '第一行输入 n。接下来 n 行，每行输入学生姓名和班号。', '按班号递增稳定排序后输出，每行一个学生：姓名 班号。', chapter_tags + ['计数排序'], [case_object('case01', '班号混合', '5\nAlice 2\nBob 0\nCindy 2\nDavid 1\nEva 0\n', class_sort('5\nAlice 2\nBob 0\nCindy 2\nDavid 1\nEva 0\n')), case_object('case02', '已按班号有序', '4\nA 0\nB 1\nC 1\nD 5\n', class_sort('4\nA 0\nB 1\nC 1\nD 5\n'))]))
    return problems


def make_tree_node(value):
    return {'val': value, 'left': None, 'right': None}


def parse_level_order_tree(tokens: list[str]):
    if not tokens or tokens[0] == '#':
        return None
    root = make_tree_node(tokens[0])
    queue = [root]
    idx = 1
    head = 0
    while head < len(queue) and idx < len(tokens):
        node = queue[head]
        head += 1
        if idx < len(tokens) and tokens[idx] != '#':
            node['left'] = make_tree_node(tokens[idx])
            queue.append(node['left'])
        idx += 1
        if idx < len(tokens) and tokens[idx] != '#':
            node['right'] = make_tree_node(tokens[idx])
            queue.append(node['right'])
        idx += 1
    return root


def serialize_level_order_tree(root) -> str:
    if root is None:
        return '#'
    out = []
    queue = [root]
    head = 0
    while head < len(queue):
        node = queue[head]
        head += 1
        if node is None:
            out.append('#')
            continue
        out.append(str(node['val']))
        queue.append(node['left'])
        queue.append(node['right'])
    while out and out[-1] == '#':
        out.pop()
    return format_seq(out)


def preorder_values(root) -> list[str]:
    if root is None:
        return []
    return [str(root['val'])] + preorder_values(root['left']) + preorder_values(root['right'])


def inorder_values(root) -> list[str]:
    if root is None:
        return []
    return inorder_values(root['left']) + [str(root['val'])] + inorder_values(root['right'])


def count_single_branch_nodes(root) -> int:
    if root is None:
        return 0
    child_count = int(root['left'] is not None) + int(root['right'] is not None)
    return int(child_count == 1) + count_single_branch_nodes(root['left']) + count_single_branch_nodes(root['right'])


def leaves_right_to_left(root) -> list[str]:
    if root is None:
        return []
    if root['left'] is None and root['right'] is None:
        return [str(root['val'])]
    return leaves_right_to_left(root['right']) + leaves_right_to_left(root['left'])


def similar_tree(a, b) -> bool:
    if a is None and b is None:
        return True
    if a is None or b is None:
        return False
    return similar_tree(a['left'], b['left']) and similar_tree(a['right'], b['right'])


def symmetric_tree(a, b) -> bool:
    if a is None and b is None:
        return True
    if a is None or b is None:
        return False
    if a['val'] != b['val']:
        return False
    return symmetric_tree(a['left'], b['right']) and symmetric_tree(a['right'], b['left'])


def copy_tree(root):
    if root is None:
        return None
    node = make_tree_node(root['val'])
    node['left'] = copy_tree(root['left'])
    node['right'] = copy_tree(root['right'])
    return node


def parent_map_preorder(root):
    out = []

    def dfs(node, parent):
        if node is None:
            return
        out.append(f"{node['val']}:{parent}")
        dfs(node['left'], node['val'])
        dfs(node['right'], node['val'])

    dfs(root, '#')
    return out


def min_branch_length(root) -> int:
    if root is None:
        return 0
    if root['left'] is None and root['right'] is None:
        return 0
    if root['left'] is None:
        return min_branch_length(root['right']) + 1
    if root['right'] is None:
        return min_branch_length(root['left']) + 1
    return min(min_branch_length(root['left']), min_branch_length(root['right'])) + 1


def find_level(root, target, allow_min=False) -> int:
    def dfs(node, depth):
        if node is None:
            return []
        current = [depth] if node['val'] == target else []
        return current + dfs(node['left'], depth + 1) + dfs(node['right'], depth + 1)

    levels = dfs(root, 1)
    if not levels:
        return 0
    return min(levels) if allow_min else levels[0]


def levels_preorder(root):
    out = []

    def dfs(node, depth):
        if node is None:
            return
        out.append(f"{node['val']}:{depth}")
        dfs(node['left'], depth + 1)
        dfs(node['right'], depth + 1)

    dfs(root, 1)
    return out


def tree_width(root) -> int:
    if root is None:
        return 0
    queue = [root]
    best = 0
    while queue:
        best = max(best, len(queue))
        nxt = []
        for node in queue:
            if node['left'] is not None:
                nxt.append(node['left'])
            if node['right'] is not None:
                nxt.append(node['right'])
        queue = nxt
    return best


def descendants_preorder(root, target) -> list[str]:
    def find(node):
        if node is None:
            return None
        if node['val'] == target:
            return node
        left = find(node['left'])
        return left if left is not None else find(node['right'])

    node = find(root)
    if node is None:
        return []
    return preorder_values(node['left']) + preorder_values(node['right'])


def build_tree_from_level_in(level: list[str], inorder: list[str]):
    if not level:
        return None
    root_val = level[0]
    root = make_tree_node(root_val)
    pos = inorder.index(root_val)
    left_in = set(inorder[:pos])
    right_in = set(inorder[pos + 1:])
    left_level = [x for x in level if x in left_in]
    right_level = [x for x in level if x in right_in]
    root['left'] = build_tree_from_level_in(left_level, inorder[:pos])
    root['right'] = build_tree_from_level_in(right_level, inorder[pos + 1:])
    return root


def is_complete_tree(root) -> bool:
    if root is None:
        return True
    queue = [root]
    seen_null = False
    head = 0
    while head < len(queue):
        node = queue[head]
        head += 1
        if node is None:
            seen_null = True
            continue
        if seen_null:
            return False
        queue.append(node['left'])
        queue.append(node['right'])
    return True


def build_adj(n: int, edges: list[tuple[int, int]], directed: bool):
    adj = [[] for _ in range(n)]
    for u, v in edges:
        adj[u].append(v)
        if not directed:
            adj[v].append(u)
    for neighbors in adj:
        neighbors.sort()
    return adj


def connected_components_count(n: int, edges: list[tuple[int, int]]) -> int:
    adj = build_adj(n, edges, directed=False)
    seen = [False] * n
    count = 0
    for i in range(n):
        if seen[i]:
            continue
        count += 1
        queue = [i]
        seen[i] = True
        head = 0
        while head < len(queue):
            u = queue[head]
            head += 1
            for v in adj[u]:
                if not seen[v]:
                    seen[v] = True
                    queue.append(v)
    return count


def bfs_path_exists(n: int, edges: list[tuple[int, int]], start: int, target: int, directed: bool) -> bool:
    adj = build_adj(n, edges, directed=directed)
    queue = [start]
    seen = {start}
    head = 0
    while head < len(queue):
        u = queue[head]
        head += 1
        if u == target:
            return True
        for v in adj[u]:
            if v not in seen:
                seen.add(v)
                queue.append(v)
    return False


def farthest_vertex_unweighted(n: int, edges: list[tuple[int, int]], start: int) -> int:
    adj = build_adj(n, edges, directed=False)
    queue = [start]
    dist = [-1] * n
    dist[start] = 0
    head = 0
    while head < len(queue):
        u = queue[head]
        head += 1
        for v in adj[u]:
            if dist[v] == -1:
                dist[v] = dist[u] + 1
                queue.append(v)
    max_dist = max(dist)
    return min(i for i, d in enumerate(dist) if d == max_dist)


def iterative_dfs_order(n: int, edges: list[tuple[int, int]], start: int) -> list[int]:
    adj = build_adj(n, edges, directed=False)
    order = []
    seen = set()
    stack = [start]
    while stack:
        u = stack.pop()
        if u in seen:
            continue
        seen.add(u)
        order.append(u)
        for v in sorted(adj[u], reverse=True):
            if v not in seen:
                stack.append(v)
    return order


def all_cycles_through_vertex(n: int, edges: list[tuple[int, int]], v: int) -> list[tuple[int, ...]]:
    adj = build_adj(n, edges, directed=False)
    results = set()

    def dfs(u: int, path: list[int], seen: set[int]):
        for nxt in adj[u]:
            if nxt == v and len(path) >= 3:
                body = tuple(path[1:])
                rev = tuple(reversed(path[1:]))
                canon = min(body, rev)
                results.add((v,) + canon + (v,))
            elif nxt not in seen and nxt > v:
                seen.add(nxt)
                path.append(nxt)
                dfs(nxt, path, seen)
                path.pop()
                seen.remove(nxt)

    for nxt in adj[v]:
        seen = {v, nxt}
        dfs(nxt, [v, nxt], seen)
    return sorted(results)


def all_simple_paths_avoid(n: int, edges: list[tuple[int, int]], start: int, target: int, banned: int) -> list[tuple[int, ...]]:
    adj = build_adj(n, edges, directed=False)
    paths = []

    def dfs(u: int, path: list[int], seen: set[int]):
        if u == target:
            paths.append(tuple(path))
            return
        for nxt in adj[u]:
            if nxt == banned or nxt in seen:
                continue
            seen.add(nxt)
            path.append(nxt)
            dfs(nxt, path, seen)
            path.pop()
            seen.remove(nxt)

    if start == banned or target == banned:
        return []
    dfs(start, [start], {start})
    return sorted(paths)


def root_to_leaf_paths_with_sum(root) -> list[tuple[list[str], int]]:
    out = []

    def dfs(node, path, total):
        if node is None:
            return
        path.append(str(node['val']))
        total += int(node['val'])
        if node['left'] is None and node['right'] is None:
            out.append((path[:], total))
        else:
            dfs(node['left'], path, total)
            dfs(node['right'], path, total)
        path.pop()

    dfs(root, [], 0)
    return out


def huffman_codes(pairs: list[tuple[str, int]]) -> dict[str, str]:
    import heapq
    heap = []
    order = 0
    for ch, weight in pairs:
        heapq.heappush(heap, (weight, order, {'ch': ch, 'left': None, 'right': None}))
        order += 1
    while len(heap) > 1:
        w1, o1, a = heapq.heappop(heap)
        w2, o2, b = heapq.heappop(heap)
        parent = {'ch': None, 'left': a, 'right': b}
        heapq.heappush(heap, (w1 + w2, order, parent))
        order += 1
    root = heap[0][2]
    codes = {}

    def dfs(node, code):
        if node['ch'] is not None:
            codes[node['ch']] = code or '0'
            return
        dfs(node['left'], code + '0')
        dfs(node['right'], code + '1')

    dfs(root, '')
    return codes


def dijkstra_shortest_length(n: int, edges: list[tuple[int, int, int]], start: int, target: int) -> int:
    import heapq
    adj = [[] for _ in range(n)]
    for u, v, w in edges:
        adj[u].append((v, w))
        adj[v].append((u, w))
    dist = [10 ** 18] * n
    dist[start] = 0
    heap = [(0, start)]
    while heap:
        d, u = heapq.heappop(heap)
        if d != dist[u]:
            continue
        if u == target:
            return d
        for v, w in adj[u]:
            nd = d + w
            if nd < dist[v]:
                dist[v] = nd
                heapq.heappush(heap, (nd, v))
    return -1


def topo_has_cycle(n: int, edges: list[tuple[int, int]]) -> bool:
    indeg = [0] * n
    adj = [[] for _ in range(n)]
    for u, v in edges:
        adj[u].append(v)
        indeg[v] += 1
    queue = [i for i in range(n) if indeg[i] == 0]
    head = 0
    seen = 0
    while head < len(queue):
        u = queue[head]
        head += 1
        seen += 1
        for v in adj[u]:
            indeg[v] -= 1
            if indeg[v] == 0:
                queue.append(v)
    return seen != n


def bst_insert(root, value: int):
    if root is None:
        return {'val': value, 'left': None, 'right': None}
    if value < root['val']:
        root['left'] = bst_insert(root['left'], value)
    else:
        root['right'] = bst_insert(root['right'], value)
    return root


def build_bst(values: list[int]):
    root = None
    for v in values:
        root = bst_insert(root, v)
    return root


def bst_inorder(root):
    if root is None:
        return []
    return bst_inorder(root['left']) + [root['val']] + bst_inorder(root['right'])


def bst_search_path(root, target: int) -> list[int]:
    path = []
    node = root
    while node is not None:
        path.append(node['val'])
        if target == node['val']:
            break
        node = node['left'] if target < node['val'] else node['right']
    return path


def bst_lca(root, a: int, b: int) -> int:
    node = root
    while node is not None:
        if a < node['val'] and b < node['val']:
            node = node['left']
        elif a > node['val'] and b > node['val']:
            node = node['right']
        else:
            return node['val']
    return -1


def bst_level(root, target: int) -> int:
    level = 1
    node = root
    while node is not None:
        if node['val'] == target:
            return level
        node = node['left'] if target < node['val'] else node['right']
        level += 1
    return 0


def bst_predecessor(values: list[int], target: int):
    arr = sorted(values)
    idx = arr.index(target)
    return None if idx == 0 else arr[idx - 1]


def bst_successor(values: list[int], target: int):
    arr = sorted(values)
    idx = arr.index(target)
    return None if idx == len(arr) - 1 else arr[idx + 1]


def chained_hash_table(size: int, keys: list[int]) -> list[list[int]]:
    table = [[] for _ in range(size)]
    for key in keys:
        bucket = key % size
        table[bucket].append(key)
    return table


def hash_asl1(size: int, keys: list[int]) -> float:
    table = chained_hash_table(size, keys)
    total = 0
    count = 0
    for bucket in table:
        for idx, _ in enumerate(bucket, start=1):
            total += idx
            count += 1
    return 0.0 if count == 0 else total / count


def build_judgeable_chapter_07(statements: list[str]) -> list[dict]:
    problems = []

    t1 = 'A B C D # E F # # # # # #'
    t2 = 'X Y Z # P # Q # # # #'
    t3 = 'A B B C D D C # # # # # # # #'

    def parse_tree(text: str):
        return parse_level_order_tree(text.strip().split())

    problems.append(judgeable_problem(7, 1, '统计单分支结点个数', statements[0], '输入一行二叉树层序序列，使用 # 表示空结点。', '输出单分支结点个数。', ['树', '二叉树'], [
        case_object('case01', '有单分支结点', f'{t2}\n', str(count_single_branch_nodes(parse_tree(t2)))),
        case_object('case02', '满二叉树', f'{t1}\n', str(count_single_branch_nodes(parse_tree(t1)))),
    ]))
    problems.append(judgeable_problem(7, 2, '后序序列逆序输出', statements[1], '第一行输入 n。第二行输入 n 个字符，表示后序遍历序列。', '按相反次序输出这些字符。', ['树', '二叉树'], [
        case_object('case01', '四个结点', '4\nD B C A\n', 'A C B D'),
        case_object('case02', '五个结点', '5\nD E B C A\n', 'A C B E D'),
    ]))
    problems.append(judgeable_problem(7, 3, '从右到左输出叶子结点', statements[2], '输入一行二叉树层序序列，使用 # 表示空结点。', '按从右到左的次序输出所有叶子结点。', ['树', '二叉树'], [
        case_object('case01', '常规二叉树', f'{t1}\n', format_seq(leaves_right_to_left(parse_tree(t1)))),
        case_object('case02', '含单分支', f'{t2}\n', format_seq(leaves_right_to_left(parse_tree(t2)))),
    ]))
    problems.append(judgeable_problem(7, 4, '判断两棵二叉树是否相似', statements[3], '输入两行二叉树层序序列，使用 # 表示空结点。', '若两棵树结构相同则输出 true，否则输出 false。', ['树', '二叉树'], [
        case_object('case01', '结构相同', f'{t1}\nX Y Z P # U V # # # # # #\n', format_bool(similar_tree(parse_tree(t1), parse_tree('X Y Z P # U V # # # # # #')))),
        case_object('case02', '结构不同', f'{t1}\n{t2}\n', format_bool(similar_tree(parse_tree(t1), parse_tree(t2)))),
    ]))
    problems.append(judgeable_problem(7, 5, '判断二叉树是否对称', statements[4], '输入一行二叉树层序序列，使用 # 表示空结点。', '若该二叉树左右对称则输出 true，否则输出 false。', ['树', '二叉树'], [
        case_object('case01', '对称二叉树', f'{t3}\n', format_bool(symmetric_tree(parse_tree(t3), parse_tree(t3)))),
        case_object('case02', '非对称二叉树', f'{t1}\n', format_bool(symmetric_tree(parse_tree(t1), parse_tree(t1)))),
    ]))
    problems.append(judgeable_problem(7, 6, '复制二叉树后输出层序序列', statements[5], '输入一行二叉树层序序列，使用 # 表示空结点。', '输出复制后得到的二叉树层序序列。', ['树', '二叉树'], [
        case_object('case01', '常规二叉树', f'{t1}\n', serialize_level_order_tree(copy_tree(parse_tree(t1)))),
        case_object('case02', '含空孩子', f'{t2}\n', serialize_level_order_tree(copy_tree(parse_tree(t2)))),
    ]))
    problems.append(judgeable_problem(7, 7, '输出各结点的双亲', statements[6], '输入一行二叉树层序序列，使用 # 表示空结点。', '按先序遍历顺序输出每个结点及其双亲，格式为 value:parent，根结点的双亲记为 #。', ['树', '二叉树'], [
        case_object('case01', '常规二叉树', f'{t1}\n', '\n'.join(parent_map_preorder(parse_tree(t1)))),
        case_object('case02', '含单分支', f'{t2}\n', '\n'.join(parent_map_preorder(parse_tree(t2)))),
    ]))
    problems.append(judgeable_problem(7, 8, '二叉树最小枝长', statements[7], '输入一行二叉树层序序列，使用 # 表示空结点。', '输出根结点到最近叶子结点的路径长度（按边数计）。', ['树', '二叉树'], [
        case_object('case01', '最近叶子较浅', f'{t2}\n', str(min_branch_length(parse_tree(t2)))),
        case_object('case02', '完全二叉树', f'{t1}\n', str(min_branch_length(parse_tree(t1)))),
    ]))
    problems.append(judgeable_problem(7, 9, '求结点绝对层次', statements[8], '第一行输入二叉树层序序列，使用 # 表示空结点。第二行输入目标结点字符 x。', '输出结点 x 的绝对层次；若不存在则输出 0。根结点层次记为 1。', ['树', '二叉树'], [
        case_object('case01', '结点存在', f'{t1}\nE\n', str(find_level(parse_tree(t1), 'E'))),
        case_object('case02', '结点不存在', f'{t1}\nX\n', str(find_level(parse_tree(t1), 'X'))),
    ]))
    problems.append(judgeable_problem(7, 10, '重复值结点的最小层次', statements[9], '第一行输入二叉树层序序列，使用 # 表示空结点。第二行输入目标字符 x。允许树中存在重复值。', '输出值为 x 的结点中最小的层次；若不存在则输出 0。', ['树', '二叉树'], [
        case_object('case01', '有重复值', 'A B A C # A D # # # # # #\nA\n', str(find_level(parse_tree('A B A C # A D # # # # # #'), 'A', allow_min=True))),
        case_object('case02', '目标不存在', f'{t1}\nX\n', str(find_level(parse_tree(t1), 'X', allow_min=True))),
    ]))
    problems.append(judgeable_problem(7, 11, '先序输出结点层次', statements[10], '输入一行二叉树层序序列，使用 # 表示空结点。', '按先序遍历顺序输出各结点层次，格式为 value:level。', ['树', '二叉树'], [
        case_object('case01', '常规二叉树', f'{t1}\n', '\n'.join(levels_preorder(parse_tree(t1)))),
        case_object('case02', '含单分支', f'{t2}\n', '\n'.join(levels_preorder(parse_tree(t2)))),
    ]))
    problems.append(judgeable_problem(7, 12, '先序思路求二叉树宽度', statements[11], '输入一行二叉树层序序列，使用 # 表示空结点。', '输出二叉树宽度。', ['树', '二叉树'], [
        case_object('case01', '常规二叉树', f'{t1}\n', str(tree_width(parse_tree(t1)))),
        case_object('case02', '单链状', f'{t2}\n', str(tree_width(parse_tree(t2)))),
    ]))
    problems.append(judgeable_problem(7, 13, '层次遍历求二叉树宽度', statements[12], '输入一行二叉树层序序列，使用 # 表示空结点。', '输出二叉树宽度。', ['树', '二叉树'], [
        case_object('case01', '常规二叉树', f'{t1}\n', str(tree_width(parse_tree(t1)))),
        case_object('case02', '对称树', f'{t3}\n', str(tree_width(parse_tree(t3)))),
    ]))
    problems.append(judgeable_problem(7, 14, '输出指定结点的子孙', statements[13], '第一行输入二叉树层序序列，使用 # 表示空结点。第二行输入唯一目标结点字符 x。', '按先序遍历顺序输出结点 x 的所有子孙；若没有子孙则输出空行。', ['树', '二叉树'], [
        case_object('case01', '有子孙', f'{t1}\nB\n', format_seq(descendants_preorder(parse_tree(t1), 'B'))),
        case_object('case02', '叶子结点', f'{t1}\nD\n', format_seq(descendants_preorder(parse_tree(t1), 'D'))),
    ]))
    problems.append(judgeable_problem(7, 15, '由层序和中序构造二叉树', statements[14], '第一行输入 n。第二行输入层序序列 level。第三行输入中序序列 in。结点值互不相同。', '输出所构造二叉树的先序遍历序列。', ['树', '二叉树', '构造'], [
        case_object('case01', '五个结点', '5\nA B C D E\nD B E A C\n', format_seq(preorder_values(build_tree_from_level_in(['A', 'B', 'C', 'D', 'E'], ['D', 'B', 'E', 'A', 'C'])))),
        case_object('case02', '七个结点', '7\nA B C D E F G\nD B E A F C G\n', format_seq(preorder_values(build_tree_from_level_in(['A', 'B', 'C', 'D', 'E', 'F', 'G'], ['D', 'B', 'E', 'A', 'F', 'C', 'G'])))),
    ]))
    problems.append(judgeable_problem(7, 16, '判断完全二叉树', statements[15], '输入一行二叉树层序序列，使用 # 表示空结点。', '若该二叉树为完全二叉树则输出 true，否则输出 false。', ['树', '二叉树'], [
        case_object('case01', '完全二叉树', 'A B C D E F # # # # # # #\n', format_bool(is_complete_tree(parse_tree('A B C D E F # # # # # # #')))),
        case_object('case02', '非完全二叉树', 'A B C # D # # # #\n', format_bool(is_complete_tree(parse_tree('A B C # D # # # #')))),
    ]))
    return problems


def build_judgeable_chapter_08(statements: list[str]) -> list[dict]:
    problems = []
    parse_tree = lambda text: parse_level_order_tree(text.strip().split())

    def parse_dir_graph(text: str):
        lines = [line.strip() for line in text.strip().splitlines()]
        n, m = map(int, lines[0].split())
        edges = [tuple(map(int, line.split())) for line in lines[1:1 + m]]
        rest = lines[1 + m:]
        return n, edges, rest

    def parse_undir_graph(text: str):
        return parse_dir_graph(text)

    problems.append(judgeable_problem(8, 1, '邻接表求入边邻接点', statements[0], '第一行输入 n 和 m。接下来 m 行每行输入一条有向边 u v。最后一行输入顶点 i。', '输出所有满足存在边 x->i 的顶点编号，按升序输出；若不存在，输出空行。', ['图', '有向图'], [
        case_object('case01', '存在多个入边', '5 6\n0 1\n2 1\n3 1\n1 4\n2 4\n4 0\n1\n', '0 2 3'),
        case_object('case02', '没有入边', '4 3\n0 1\n1 2\n2 3\n0\n', ''),
    ]))
    problems.append(judgeable_problem(8, 2, '邻接矩阵求入边邻接点', statements[1], '第一行输入 n 和 m。接下来 m 行每行输入一条有向边 u v。最后一行输入顶点 i。', '输出所有满足存在边 x->i 的顶点编号，按升序输出；若不存在，输出空行。', ['图', '有向图'], [
        case_object('case01', '存在多个入边', '4 4\n0 2\n1 2\n3 2\n2 0\n2\n', '0 1 3'),
        case_object('case02', '没有入边', '3 1\n0 1\n2\n', ''),
    ]))

    def remove_edge_result(text: str) -> str:
        n, edges, rest = parse_dir_graph(text)
        u, v = map(int, rest[0].split())
        removed = False
        kept = []
        for a, b in edges:
            if not removed and a == u and b == v:
                removed = True
                continue
            kept.append((a, b))
        kept.sort()
        return '\n'.join(f'{a} {b}' for a, b in kept)

    problems.append(judgeable_problem(8, 3, '删除有向边', statements[2], '第一行输入 n 和 m。接下来 m 行每行输入一条有向边 u v。最后一行输入待删除的边 i j。', '删除一条 i->j 后，按字典序输出剩余所有边，每行一条。', ['图', '有向图'], [
        case_object('case01', '删除存在的边', '4 5\n0 1\n0 2\n1 2\n2 3\n0 2\n0 2\n', remove_edge_result('4 5\n0 1\n0 2\n1 2\n2 3\n0 2\n0 2\n')),
        case_object('case02', '图中只有一条目标边', '3 2\n0 1\n1 2\n1 2\n', remove_edge_result('3 2\n0 1\n1 2\n1 2\n')),
    ]))
    problems.append(judgeable_problem(8, 4, '连通分量个数', statements[3], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。', '输出无向图的连通分量个数。', ['图', '无向图'], [
        case_object('case01', '两个分量', '6 4\n0 1\n1 2\n3 4\n4 5\n', str(connected_components_count(6, [(0, 1), (1, 2), (3, 4), (4, 5)]))),
        case_object('case02', '单个分量', '4 3\n0 1\n1 2\n2 3\n', str(connected_components_count(4, [(0, 1), (1, 2), (2, 3)]))),
    ]))
    problems.append(judgeable_problem(8, 5, 'BFS 判断路径是否存在', statements[4], '第一行输入 n 和 m。接下来 m 行每行输入一条有向边 u v。最后一行输入起点 i 和终点 j。', '若从 i 能到达 j，输出 true，否则输出 false。', ['图', '有向图', 'BFS'], [
        case_object('case01', '存在路径', '5 5\n0 1\n1 2\n2 3\n0 4\n4 3\n0 3\n', format_bool(bfs_path_exists(5, [(0, 1), (1, 2), (2, 3), (0, 4), (4, 3)], 0, 3, True))),
        case_object('case02', '不存在路径', '4 2\n0 1\n2 3\n0 3\n', format_bool(bfs_path_exists(4, [(0, 1), (2, 3)], 0, 3, True))),
    ]))
    problems.append(judgeable_problem(8, 6, '最远最短路顶点', statements[5], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。最后一行输入起点 v。图保证连通。', '输出距离顶点 v 最远的顶点编号；若有多个，输出编号最小者。', ['图', '无向图', '最短路'], [
        case_object('case01', '路径图', '5 4\n0 1\n1 2\n2 3\n3 4\n0\n', str(farthest_vertex_unweighted(5, [(0, 1), (1, 2), (2, 3), (3, 4)], 0))),
        case_object('case02', '星型图', '5 4\n0 1\n0 2\n0 3\n0 4\n2\n', str(farthest_vertex_unweighted(5, [(0, 1), (0, 2), (0, 3), (0, 4)], 2))),
    ]))
    problems.append(judgeable_problem(8, 7, '非递归 DFS 遍历序列', statements[6], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。最后一行输入起点 u。遍历时邻接点按编号升序访问。', '输出非递归 DFS 访问序列。', ['图', '无向图', 'DFS'], [
        case_object('case01', '常规图', '6 6\n0 1\n0 2\n1 3\n1 4\n2 5\n4 5\n0\n', format_seq(iterative_dfs_order(6, [(0, 1), (0, 2), (1, 3), (1, 4), (2, 5), (4, 5)], 0))),
        case_object('case02', '链式图', '4 3\n0 1\n1 2\n2 3\n1\n', format_seq(iterative_dfs_order(4, [(0, 1), (1, 2), (2, 3)], 1))),
    ]))

    def cycle_lines(cycles):
        return '\n'.join(format_seq(cycle) for cycle in cycles)

    cyc_edges = [(0, 1), (1, 2), (2, 0), (2, 3), (3, 4)]
    problems.append(judgeable_problem(8, 8, '判断经过指定顶点的简单回路是否存在', statements[7], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。最后一行输入顶点 v。', '若存在经过顶点 v 的简单回路，输出 true，否则输出 false。', ['图', '无向图', '环'], [
        case_object('case01', '存在回路', '5 5\n0 1\n1 2\n2 0\n2 3\n3 4\n0\n', format_bool(len(all_cycles_through_vertex(5, cyc_edges, 0)) > 0)),
        case_object('case02', '不存在回路', '4 3\n0 1\n1 2\n2 3\n1\n', format_bool(len(all_cycles_through_vertex(4, [(0, 1), (1, 2), (2, 3)], 1)) > 0)),
    ]))
    problems.append(judgeable_problem(8, 9, '输出一条经过指定顶点的简单回路', statements[8], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。最后一行输入顶点 v。', '若存在经过 v 的简单回路，输出按规范化后字典序最小的一条回路，起点和终点都为 v；若不存在，输出 NONE。', ['图', '无向图', '环'], [
        case_object('case01', '存在回路', '5 5\n0 1\n1 2\n2 0\n2 3\n3 4\n0\n', cycle_lines(all_cycles_through_vertex(5, cyc_edges, 0)[:1]) or 'NONE'),
        case_object('case02', '不存在回路', '4 3\n0 1\n1 2\n2 3\n1\n', cycle_lines(all_cycles_through_vertex(4, [(0, 1), (1, 2), (2, 3)], 1)[:1]) or 'NONE'),
    ]))
    multi_cycles_edges = [(0, 1), (1, 2), (2, 0), (0, 3), (3, 2), (2, 4), (4, 0)]
    problems.append(judgeable_problem(8, 10, '输出所有经过指定顶点的简单回路', statements[9], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。最后一行输入顶点 v。', '输出所有经过 v 的不同简单回路，每行一条，起点和终点都为 v，按字典序输出；若不存在，输出 NONE。', ['图', '无向图', '环'], [
        case_object('case01', '存在多条回路', '5 7\n0 1\n1 2\n2 0\n0 3\n3 2\n2 4\n4 0\n0\n', cycle_lines(all_cycles_through_vertex(5, multi_cycles_edges, 0)) or 'NONE'),
        case_object('case02', '不存在回路', '4 3\n0 1\n1 2\n2 3\n2\n', cycle_lines(all_cycles_through_vertex(4, [(0, 1), (1, 2), (2, 3)], 2)) or 'NONE'),
    ]))
    path_edges = [(0, 1), (1, 2), (0, 2), (2, 3), (1, 3), (3, 4)]
    problems.append(judgeable_problem(8, 11, '输出避开指定顶点的所有简单路径', statements[10], '第一行输入 n 和 m。接下来 m 行每行输入一条无向边 u v。最后一行输入起点 u、终点 v 和禁止经过的顶点 w。', '输出所有从 u 到 v 且不经过 w 的简单路径，每行一条；若不存在，输出 NONE。', ['图', '无向图', '路径'], [
        case_object('case01', '存在两条路径', '5 6\n0 1\n1 2\n0 2\n2 3\n1 3\n3 4\n0 3 2\n', '\n'.join(format_seq(p) for p in all_simple_paths_avoid(5, path_edges, 0, 3, 2)) or 'NONE'),
        case_object('case02', '不存在路径', '5 6\n0 1\n1 2\n0 2\n2 3\n1 3\n3 4\n0 4 3\n', '\n'.join(format_seq(p) for p in all_simple_paths_avoid(5, path_edges, 0, 4, 3)) or 'NONE'),
    ]))
    int_tree = '5 4 8 11 # 13 4 7 2 # # 5 1'
    problems.append(judgeable_problem(8, 12, '输出根到叶路径及路径和', statements[11], '输入一行整数二叉树层序序列，使用 # 表示空结点。', '按从左到右的叶子顺序输出每条根到叶路径及其路径和，格式为 a->b->c = sum。', ['树', '二叉树'], [
        case_object('case01', '多条路径', f'{int_tree}\n', '\n'.join('->'.join(path) + f' = {s}' for path, s in root_to_leaf_paths_with_sum(parse_tree(int_tree)))),
        case_object('case02', '单结点树', '7\n', '\n'.join('->'.join(path) + f' = {s}' for path, s in root_to_leaf_paths_with_sum(parse_tree('7')))),
    ]))

    def paths_with_target_sum(tree_text: str, target: int) -> str:
        root = parse_tree(tree_text)
        lines = []
        for path, s in root_to_leaf_paths_with_sum(root):
            if s == target:
                lines.append('->'.join(path))
        return '\n'.join(lines) or 'NONE'

    problems.append(judgeable_problem(8, 13, '输出路径和等于 sum 的根到叶路径', statements[12], '第一行输入整数二叉树层序序列，使用 # 表示空结点。第二行输入目标和 sum。', '输出所有路径和等于 sum 的根到叶路径，每行一条；若不存在，输出 NONE。', ['树', '二叉树', '路径和'], [
        case_object('case01', '存在目标路径', f'{int_tree}\n22\n', paths_with_target_sum(int_tree, 22)),
        case_object('case02', '不存在目标路径', f'{int_tree}\n100\n', paths_with_target_sum(int_tree, 100)),
    ]))
    codes1 = huffman_codes([('A', 5), ('B', 9), ('C', 12), ('D', 13)])
    codes2 = huffman_codes([('X', 2), ('Y', 7), ('Z', 11)])
    problems.append(judgeable_problem(8, 14, '输出哈夫曼编码', statements[13], '第一行输入 n。接下来 n 行每行输入一个字符和其权值，权值互不相同。', '按字符字典序输出每个字符的哈夫曼编码，格式为 ch code。', ['树', '哈夫曼'], [
        case_object('case01', '四个字符', '4\nA 5\nB 9\nC 12\nD 13\n', '\n'.join(f'{k} {codes1[k]}' for k in sorted(codes1))),
        case_object('case02', '三个字符', '3\nX 2\nY 7\nZ 11\n', '\n'.join(f'{k} {codes2[k]}' for k in sorted(codes2))),
    ]))
    problems.append(judgeable_problem(8, 15, 'Dijkstra 最短路径长度', statements[14], '第一行输入 n 和 m。接下来 m 行每行输入一条无向带权边 u v w。最后一行输入起点 s 和终点 t。', '输出 s 到 t 的最短路径长度；若不可达，输出 -1。', ['图', '最短路', 'Dijkstra'], [
        case_object('case01', '存在最短路', '5 6\n0 1 2\n1 2 3\n0 2 10\n2 3 1\n3 4 4\n1 4 20\n0 4\n', str(dijkstra_shortest_length(5, [(0, 1, 2), (1, 2, 3), (0, 2, 10), (2, 3, 1), (3, 4, 4), (1, 4, 20)], 0, 4))),
        case_object('case02', '另一组数据', '4 4\n0 1 5\n1 2 2\n0 2 9\n2 3 1\n0 3\n', str(dijkstra_shortest_length(4, [(0, 1, 5), (1, 2, 2), (0, 2, 9), (2, 3, 1)], 0, 3))),
    ]))
    problems.append(judgeable_problem(8, 16, '拓扑排序判断有向图是否有回路', statements[15], '第一行输入 n 和 m。接下来 m 行每行输入一条有向边 u v。', '若图中存在回路则输出 true，否则输出 false。', ['图', '有向图', '拓扑排序'], [
        case_object('case01', '有回路', '4 4\n0 1\n1 2\n2 0\n2 3\n', format_bool(topo_has_cycle(4, [(0, 1), (1, 2), (2, 0), (2, 3)]))),
        case_object('case02', '无回路', '4 3\n0 1\n1 2\n2 3\n', format_bool(topo_has_cycle(4, [(0, 1), (1, 2), (2, 3)]))),
    ]))
    return problems


def build_judgeable_chapter_09(statements: list[str]) -> list[dict]:
    problems = []

    def arr_from_text(text: str):
        lines = [line.strip() for line in text.strip().splitlines()]
        n = int(lines[0])
        arr = list(map(int, lines[1].split()))
        return arr

    def binary_compare_count(arr: list[int], k: int) -> int:
        low, high = 0, len(arr) - 1
        cnt = 0
        while low <= high:
            mid = (low + high) // 2
            cnt += 1
            if arr[mid] == k:
                return cnt
            cnt += 1
            if k < arr[mid]:
                high = mid - 1
            else:
                low = mid + 1
        return cnt

    def binary_path(arr: list[int], k: int) -> list[int]:
        low, high = 0, len(arr) - 1
        path = []
        while low <= high:
            mid = (low + high) // 2
            path.append(arr[mid])
            if arr[mid] == k:
                return path
            if k < arr[mid]:
                high = mid - 1
            else:
                low = mid + 1
        return path

    problems.append(judgeable_problem(9, 1, '同时求最大值和最小值', statements[0], '第一行输入 n。第二行输入 n 个整数。', '输出两个整数：最大值和最小值。', ['查找', '数组'], [
        case_object('case01', '正负混合', '6\n3 9 -2 7 5 0\n', '9 -2'),
        case_object('case02', '单调递增', '5\n1 2 3 4 5\n', '5 1'),
    ]))
    problems.append(judgeable_problem(9, 2, '同时求最大值和次大值', statements[1], '第一行输入 n。第二行输入 n 个整数。', '输出两个整数：最大值和次大值。', ['查找', '数组'], [
        case_object('case01', '常规情况', '6\n3 9 -2 7 5 0\n', '9 7'),
        case_object('case02', '含负数', '5\n-1 -5 -3 -2 -4\n', '-1 -2'),
    ]))
    problems.append(judgeable_problem(9, 3, '折半查找比较次数', statements[2], '第一行输入 n 和 k。第二行输入 n 个递增整数，且保证 k 存在。', '输出成功查找到 k 所需的关键字比较次数。若 R[mid]==k 计 1 次；若继续判断 k<R[mid] 或 k>R[mid]，额外再计 1 次。', ['查找', '折半查找'], [
        case_object('case01', '命中中间层', '7 13\n1 5 9 13 17 21 25\n', str(binary_compare_count([1, 5, 9, 13, 17, 21, 25], 13))),
        case_object('case02', '命中较深层', '8 14\n2 4 6 8 10 12 14 16\n', str(binary_compare_count([2, 4, 6, 8, 10, 12, 14, 16], 14))),
    ]))
    problems.append(judgeable_problem(9, 4, '折半查找路径', statements[3], '第一行输入 n 和 k。第二行输入 n 个递增整数，且保证 k 存在。', '输出成功查找到 k 时依次比较到的关键字序列。', ['查找', '折半查找'], [
        case_object('case01', '查找路径一', '7 17\n1 5 9 13 17 21 25\n', format_seq(binary_path([1, 5, 9, 13, 17, 21, 25], 17))),
        case_object('case02', '查找路径二', '8 4\n2 4 6 8 10 12 14 16\n', format_seq(binary_path([2, 4, 6, 8, 10, 12, 14, 16], 4))),
    ]))
    problems.append(judgeable_problem(9, 5, '判断是否存在固定点', statements[4], '第一行输入 n。第二行输入 n 个严格递增整数。', '若存在下标 i 满足 R[i]=i，则输出 true，否则输出 false。下标从 0 开始。', ['查找', '折半查找'], [
        case_object('case01', '存在固定点', '6\n-1 0 2 4 6 8\n', format_bool(True)),
        case_object('case02', '不存在固定点', '5\n-3 -1 1 5 9\n', format_bool(False)),
    ]))
    problems.append(judgeable_problem(9, 6, '统计有序表中 x 的出现次数', statements[5], '第一行输入 n 和 x。第二行输入 n 个非递减整数。', '输出整数 x 在序列中出现的次数。', ['查找', '有序表'], [
        case_object('case01', '多次出现', '8 5\n1 3 5 5 5 7 9 9\n', '3'),
        case_object('case02', '未出现', '6 4\n1 2 3 5 6 7\n', '0'),
    ]))

    def lower_median_two(a: list[int], b: list[int]) -> int:
        merged = sorted(a + b)
        return merged[len(a) - 1]

    problems.append(judgeable_problem(9, 7, '两个等长升序序列的中位数', statements[6], '第一行输入 n。第二行输入序列 A 的 n 个整数。第三行输入序列 B 的 n 个整数。', '输出两个序列合并后得到的 lower median。', ['查找', '中位数'], [
        case_object('case01', '教材示例型', '5\n11 13 15 17 19\n2 4 6 8 20\n', str(lower_median_two([11, 13, 15, 17, 19], [2, 4, 6, 8, 20]))),
        case_object('case02', '另一组数据', '4\n1 3 5 7\n2 4 6 8\n', str(lower_median_two([1, 3, 5, 7], [2, 4, 6, 8]))),
    ]))

    bst_values1 = [8, 3, 10, 1, 6, 14, 4, 7, 13]
    bst_values2 = [15, 9, 20, 5, 12, 18, 23, 11]
    bst1 = build_bst(bst_values1)
    bst2 = build_bst(bst_values2)

    problems.append(judgeable_problem(9, 8, 'BST 关键字递减输出', statements[7], '第一行输入 n。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。', '按递减顺序输出 BST 中所有关键字。', ['查找', 'BST'], [
        case_object('case01', '经典 BST', '9\n8 3 10 1 6 14 4 7 13\n', format_seq(reversed(bst_inorder(bst1)))),
        case_object('case02', '另一棵 BST', '8\n15 9 20 5 12 18 23 11\n', format_seq(reversed(bst_inorder(bst2)))),
    ]))
    problems.append(judgeable_problem(9, 9, 'BST 查找路径', statements[8], '第一行输入 n 和 x。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。保证 x 存在。', '输出查找关键字 x 时经过的结点关键字序列。', ['查找', 'BST'], [
        case_object('case01', '查找 7', '9 7\n8 3 10 1 6 14 4 7 13\n', format_seq(bst_search_path(bst1, 7))),
        case_object('case02', '查找 11', '8 11\n15 9 20 5 12 18 23 11\n', format_seq(bst_search_path(bst2, 11))),
    ]))
    problems.append(judgeable_problem(9, 10, 'BST 最近公共祖先', statements[9], '第一行输入 n、x、y。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。保证 x 和 y 都存在。', '输出 x 和 y 的最近公共祖先关键字。', ['查找', 'BST', 'LCA'], [
        case_object('case01', 'LCA 在根下方', '9 1 7\n8 3 10 1 6 14 4 7 13\n', str(bst_lca(bst1, 1, 7))),
        case_object('case02', 'LCA 为根', '8 11 23\n15 9 20 5 12 18 23 11\n', str(bst_lca(bst2, 11, 23))),
    ]))
    problems.append(judgeable_problem(9, 11, 'BST 中小于等于 x 的关键字', statements[10], '第一行输入 n 和 x。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。', '按递增顺序输出所有小于等于 x 的关键字。', ['查找', 'BST'], [
        case_object('case01', '截取前缀', '9 7\n8 3 10 1 6 14 4 7 13\n', format_seq([v for v in bst_inorder(bst1) if v <= 7])),
        case_object('case02', '全部满足', '8 30\n15 9 20 5 12 18 23 11\n', format_seq([v for v in bst_inorder(bst2) if v <= 30])),
    ]))
    problems.append(judgeable_problem(9, 12, 'BST 前 m 小结点序列', statements[11], '第一行输入 n 和 m。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。', '按递增顺序输出前 m 小的关键字。', ['查找', 'BST'], [
        case_object('case01', '取前三小', '9 3\n8 3 10 1 6 14 4 7 13\n', format_seq(bst_inorder(bst1)[:3])),
        case_object('case02', '取五小', '8 5\n15 9 20 5 12 18 23 11\n', format_seq(bst_inorder(bst2)[:5])),
    ]))
    problems.append(judgeable_problem(9, 13, 'BST 结点层次', statements[12], '第一行输入 n 和 x。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。保证 x 存在。', '输出关键字 x 所在结点的层次，根结点层次为 1。', ['查找', 'BST'], [
        case_object('case01', '层次为 4', '9 7\n8 3 10 1 6 14 4 7 13\n', str(bst_level(bst1, 7))),
        case_object('case02', '层次为 4', '8 11\n15 9 20 5 12 18 23 11\n', str(bst_level(bst2, 11))),
    ]))
    problems.append(judgeable_problem(9, 14, 'BST 前驱结点', statements[13], '第一行输入 n 和 x。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。保证 x 存在。', '输出关键字 x 的前驱结点值；若不存在，输出 NULL。', ['查找', 'BST'], [
        case_object('case01', '存在前驱', '9 6\n8 3 10 1 6 14 4 7 13\n', str(bst_predecessor(bst_values1, 6))),
        case_object('case02', '不存在前驱', '9 1\n8 3 10 1 6 14 4 7 13\n', 'NULL'),
    ]))
    problems.append(judgeable_problem(9, 15, 'BST 后继结点', statements[14], '第一行输入 n 和 x。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。保证 x 存在。', '输出关键字 x 的后继结点值；若不存在，输出 NULL。', ['查找', 'BST'], [
        case_object('case01', '存在后继', '9 6\n8 3 10 1 6 14 4 7 13\n', str(bst_successor(bst_values1, 6))),
        case_object('case02', '不存在后继', '9 14\n8 3 10 1 6 14 4 7 13\n', 'NULL'),
    ]))
    problems.append(judgeable_problem(9, 16, 'BST 中第一个大于 x 的结点', statements[15], '第一行输入 n 和 x。第二行输入 n 个整数，表示按顺序插入到 BST 中的关键字。', '输出 BST 中第一个大于 x 的关键字（即中序后继意义下的最小大于 x 元素）；若不存在，输出 NULL。', ['查找', 'BST'], [
        case_object('case01', '存在答案', '9 7\n8 3 10 1 6 14 4 7 13\n', '8'),
        case_object('case02', '不存在答案', '9 20\n8 3 10 1 6 14 4 7 13\n', 'NULL'),
    ]))

    def hash_remove_output(size: int, keys: list[int], target: int) -> str:
        table = chained_hash_table(size, keys)
        bucket = target % size
        if target in table[bucket]:
            table[bucket].remove(target)
        return '\n'.join(f'{i}: {" ".join(str(x) for x in row)}'.rstrip() for i, row in enumerate(table))

    problems.append(judgeable_problem(9, 17, '链地址哈希表删除关键字', statements[16], '第一行输入桶数 m 和关键字个数 n。第二行输入 n 个整数，按顺序插入哈希表，哈希函数为 key mod m，链表采用尾插法。第三行输入待删除关键字 k。', '输出删除后的哈希表。每行格式为 i: 后接该桶内元素，按链中次序输出。', ['查找', '哈希'], [
        case_object('case01', '删除成功', '5 7\n12 7 22 17 5 14 9\n17\n', hash_remove_output(5, [12, 7, 22, 17, 5, 14, 9], 17)),
        case_object('case02', '关键字不存在', '4 5\n8 1 5 9 13\n7\n', hash_remove_output(4, [8, 1, 5, 9, 13], 7)),
    ]))
    problems.append(judgeable_problem(9, 18, '链地址哈希表成功查找 ASL', statements[17], '第一行输入桶数 m 和关键字个数 n。第二行输入 n 个整数，按顺序插入哈希表，哈希函数为 key mod m，链表采用尾插法。', '输出成功查找平均长度，保留两位小数。', ['查找', '哈希'], [
        case_object('case01', '多桶分布', '5 7\n12 7 22 17 5 14 9\n', f'{hash_asl1(5, [12, 7, 22, 17, 5, 14, 9]):.2f}'),
        case_object('case02', '分布更集中', '4 5\n8 1 5 9 13\n', f'{hash_asl1(4, [8, 1, 5, 9, 13]):.2f}'),
    ]))
    return problems


JUDGEABLE_CHAPTER_BUILDERS = {
    3: build_judgeable_chapter_03,
    4: build_judgeable_chapter_04,
    5: build_judgeable_chapter_05,
    6: build_judgeable_chapter_06,
    7: build_judgeable_chapter_07,
    8: build_judgeable_chapter_08,
    9: build_judgeable_chapter_09,
    10: build_judgeable_chapter_10,
}


def generate_section_json(chapter: dict, section: tuple[str, str, int, int]) -> Path:
    key, label, _, _ = section
    section_dir = BOOK_WORK / f'chapter_{chapter["num"]:02d}' / key
    text_path = extract_section_text(chapter, section)
    out_path = section_dir / 'llm.json'
    if chapter['num'] in JUDGEABLE_CHAPTER_BUILDERS and key == 'alg':
        statements = CURATED_SCREENSHOT_STATEMENTS.get(chapter['num']) or extract_problem_statements(text_path.read_text(encoding='utf-8'))
        payload = {'problems': JUDGEABLE_CHAPTER_BUILDERS[chapter['num']](statements)}
        out_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding='utf-8')
        return out_path
    if chapter['num'] not in CURATED_SCREENSHOT_STATEMENTS and out_path.exists() and out_path.stat().st_size > 0:
        try:
            cached = json.loads(out_path.read_text(encoding='utf-8'))
            if cached.get('problems'):
                return out_path
        except Exception:
            pass
    prompt = build_prompt(chapter, label, text_path.read_text(encoding='utf-8'))
    current_prompt = prompt
    for attempt in range(1, 4):
        log(f'LLM {chapter["folder"]} {label} attempt {attempt}')
        try:
            raw_response = call_deepseek_raw(current_prompt)
            (section_dir / f'llm_attempt_{attempt}.txt').write_text(raw_response, encoding='utf-8')
            result = parse_model_json(raw_response)
            out_path.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
            return out_path
        except Exception as exc:
            if attempt >= 3:
                log(f'LLM unavailable for {chapter["folder"]} {label}, falling back to local draft generation: {exc}')
                result = build_local_draft_payload(chapter, label, section_dir, text_path.read_text(encoding='utf-8'))
                out_path.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
                return out_path
            current_prompt = build_fix_prompt(raw_response, str(exc)) if 'raw_response' in locals() else current_prompt
            time.sleep(2)
    raise RuntimeError('unreachable')



def chapter_problems(chapter: dict) -> list[dict]:
    problems = []
    counter = 1
    for section in chapter['sections']:
        llm_path = generate_section_json(chapter, section)
        data = json.loads(llm_path.read_text(encoding='utf-8'))
        for problem in data.get('problems', []):
            problems.append(normalize_problem(problem, chapter['num'], chapter['folder'], counter))
            counter += 1
    return problems


def now_str() -> str:
    return datetime.now().strftime('%Y-%m-%d %H:%M:%S')


def integrate_library(chapter_payloads: dict[int, list[dict]]) -> None:
    store = json.loads(LIBRARY_STORE.read_text(encoding='utf-8-sig'))
    selected_chapters_meta = [chapter for chapter in CHAPTERS if chapter['num'] in chapter_payloads]
    chapter_folder_names = {chapter['folder'] for chapter in selected_chapters_meta}
    selected = set(store.get('selectedProblemIds', []))

    builtin_folder = None
    for folder in store['folders']:
        if folder.get('kind') == 'builtin':
            builtin_folder = folder
            break
    if builtin_folder is None:
        raise RuntimeError('builtin folder not found')

    removed_folder_ids = {folder['folderId'] for folder in store['folders'] if folder.get('name') in chapter_folder_names}
    if removed_folder_ids:
        removed_problem_ids = {p['libraryProblemId'] for p in store['problems'] if p['folderId'] in removed_folder_ids}
        store['folders'] = [folder for folder in store['folders'] if folder['folderId'] not in removed_folder_ids]
        store['problems'] = [problem for problem in store['problems'] if problem['folderId'] not in removed_folder_ids]
        selected -= removed_problem_ids

    for chapter in selected_chapters_meta:
        folder_id = uuid4().hex
        folder = {
            'folderId': folder_id,
            'name': chapter['folder'],
            'kind': 'chapter',
            'createdAt': now_str(),
            'isProtected': False,
        }
        store['folders'].append(folder)
        for problem in chapter_payloads[chapter['num']]:
            library_problem_id = uuid4().hex
            store['problems'].append({
                'libraryProblemId': library_problem_id,
                'folderId': folder_id,
                'sourceType': 'book_adapted',
                'sourceName': chapter['folder'],
                **problem,
            })
            selected.add(library_problem_id)

    store['selectedProblemIds'] = list(selected)
    LIBRARY_STORE.write_text(json.dumps(store, ensure_ascii=False, indent=4), encoding='utf-8')


def stop_service():
    if STOP_SCRIPT.exists():
        run(['powershell', '-ExecutionPolicy', 'Bypass', '-File', str(STOP_SCRIPT)], cwd=ROOT, capture=True, check=False)


def start_service():
    if START_SCRIPT.exists():
        run(['powershell', '-ExecutionPolicy', 'Bypass', '-File', str(START_SCRIPT)], cwd=ROOT, capture=True, check=True)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument('--chapters', default='all', help='comma separated chapter numbers, excluding built-in chapter 2 by default')
    parser.add_argument('--section-keys', default='all', help='comma separated section keys like alg,basic,app')
    parser.add_argument('--stage', choices=['extract', 'generate', 'integrate', 'all'], default='all')
    return parser.parse_args()


def selected_chapters(spec: str) -> list[dict]:
    if spec == 'all':
        return CHAPTERS
    wanted = {int(x.strip()) for x in spec.split(',') if x.strip()}
    return [chapter for chapter in CHAPTERS if chapter['num'] in wanted]


def filter_sections(chapters: list[dict], section_spec: str) -> list[dict]:
    if section_spec == 'all':
        return chapters
    wanted = {x.strip() for x in section_spec.split(',') if x.strip()}
    filtered = []
    for chapter in chapters:
        sections = [section for section in chapter['sections'] if section[0] in wanted]
        if sections:
            cloned = dict(chapter)
            cloned['sections'] = sections
            filtered.append(cloned)
    return filtered


def main() -> int:
    args = parse_args()
    ensure_ocr_exe()
    chapters = filter_sections(selected_chapters(args.chapters), args.section_keys)
    BOOK_WORK.mkdir(parents=True, exist_ok=True)

    if args.stage == 'extract':
        for chapter in chapters:
            for section in chapter['sections']:
                extract_section_text(chapter, section)
        return 0

    if args.stage == 'generate':
        for chapter in chapters:
            chapter_problems(chapter)
        return 0

    if args.stage == 'integrate':
        payloads = {chapter['num']: chapter_problems(chapter) for chapter in chapters}
        stop_service()
        integrate_library(payloads)
        start_service()
        return 0

    payloads = {}
    for chapter in chapters:
        payloads[chapter['num']] = chapter_problems(chapter)
    stop_service()
    integrate_library(payloads)
    start_service()
    return 0


if __name__ == '__main__':
    sys.exit(main())
