import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart'; // 달력 패키지
import 'package:intl/intl.dart'; // 한국어 날짜 및 시간 포맷팅
import 'package:google_fonts/google_fonts.dart'; // 구글 폰트 패키지

void main() {
  runApp(const DDayApp());
}

// [AI 코드 활용 및 출처] 본 앱의 TableCalendar 연동, showTimePicker 시간 선택, 매달 반복 계산 로직 및 중요 일정 고정 + 날짜 임박순 정렬, Network/Asset 혼합 이미지 분기 처리, 달력 내 일정 마커(eventLoader) 연동 및 Google Fonts(IBM Plex Sans KR) 앱 전체 일괄 적용 기능은 Gemini(AI)를 통해 작성되었습니다.
class DDayApp extends StatelessWidget {
  const DDayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'D-Day 기념일 계산기',
      theme: ThemeData(
        useMaterial3: false,
        primarySwatch: Colors.indigo,
        // 앱 전체의 기본 텍스트 테마를 IBM Plex Sans KR로 일괄 변경합니다.
        textTheme: GoogleFonts.ibmPlexSansKrTextTheme(
          Theme.of(context).textTheme,
        ),
        // 상단 앱바 타이틀용 폰트 스타일 지정
        appBarTheme: AppBarTheme(
          titleTextStyle: GoogleFonts.ibmPlexSansKr(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w500, // 대문 타이틀은 살짝 두껍게 처리
          ),
        ),
      ),
      home: const DDayCalendarPage(),
    );
  }
}

class DDayCalendarPage extends StatefulWidget {
  const DDayCalendarPage({super.key});

  @override
  State<DDayCalendarPage> createState() => _DDayCalendarPageState();
}

class _DDayCalendarPageState extends State<DDayCalendarPage> {
  // 달력 상태 관리 변수
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  // 사용자가 직접 추가할 리스트 변수
  final List<Map<String, dynamic>> _myDDayList = [];

  // 다이얼로그 내부 옵션용 변수
  bool _dialogIsMonthlyRepeat = false;
  bool _dialogIsPinned = false;

  // 일반/약속만 그대로 인터넷 URL을 유지하고, 나머지는 내 자산 경로로 지정했습니다!
  final List<Map<String, String>> _categories = [
    {"name": "일반/약속", "url": "https://cdn-icons-png.flaticon.com/512/747/747376.png"},
    {"name": "병원/건강", "url": "assets/logo_hospital.png"},
    {"name": "시험/공부", "url": "assets/logo_study.png"},
    {"name": "기념일/생일", "url": "assets/logo_cake.png"},
    {"name": "여행/휴가", "url": "assets/logo_travel.png"},
  ];

  // 경로가 assets로 시작하면 Image.asset을, 아니면 Image.network를 알아서 반환하는 지능형 감별사 함수
  Widget _buildCategoryContainer(String url, double width, double height) {
    if (url.startsWith('assets/')) {
      return Image.asset(url, width: width, height: height, fit: BoxFit.cover);
    } else {
      return Image.network(url, width: width, height: height, fit: BoxFit.cover);
    }
  }

  // 고급 디데이 계산 함수 (매달 반복 옵션 반영)
  int _calculateDDay(DateTime eventDate, bool isMonthlyRepeat) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    if (isMonthlyRepeat) {
      var targetDate = DateTime(now.year, now.month, eventDate.day);
      if (targetDate.isBefore(today)) {
        targetDate = DateTime(now.year, now.month + 1, eventDate.day);
      }
      return targetDate.difference(today).inDays;
    } else {
      final target = DateTime(eventDate.year, eventDate.month, eventDate.day);
      return target.difference(today).inDays;
    }
  }

  // 상단 고정을 유지하면서, 남은 디데이(임박순) 대로 정렬하는 기능
  List<Map<String, dynamic>> _getSortedList() {
    List<Map<String, dynamic>> pinned = _myDDayList.where((item) => item['isPinned'] == true).toList();
    List<Map<String, dynamic>> unpinned = _myDDayList.where((item) => item['isPinned'] != true).toList();

    pinned.sort((a, b) {
      int dDayA = _calculateDDay(a['date'], a['isMonthlyRepeat'] ?? false);
      int dDayB = _calculateDDay(b['date'], b['isMonthlyRepeat'] ?? false);
      return dDayA.compareTo(dDayB);
    });

    unpinned.sort((a, b) {
      int dDayA = _calculateDDay(a['date'], a['isMonthlyRepeat'] ?? false);
      int dDayB = _calculateDDay(b['date'], b['isMonthlyRepeat'] ?? false);
      return dDayA.compareTo(dDayB);
    });

    return [...pinned, ...unpinned];
  }

  // 달력의 날짜마다 일치하는 일정이 있는지 체크하여 이벤트를 로드해 주는 함수
  List<dynamic> _getEventsForDay(DateTime day) {
    return _myDDayList.where((event) {
      final eventDate = event['date'] as DateTime;
      final isRepeat = event['isMonthlyRepeat'] ?? false;
      
      if (isRepeat) {
        return eventDate.day == day.day;
      } else {
        return eventDate.year == day.year &&
               eventDate.month == day.month &&
               eventDate.day == day.day;
      }
    }).toList();
  }

  // 1. [추가] 팝업 창
  void _showAddDialog(DateTime chosenDate) {
    TextEditingController titleController = TextEditingController();
    String selectedImageUrl = _categories[0]["url"]!;
    TimeOfDay? selectedTime;
    
    _dialogIsMonthlyRepeat = false;
    _dialogIsPinned = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20, right: 20, top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "${chosenDate.year}년 ${chosenDate.month}월 ${chosenDate.day}일 일정 등록",
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo),
              ),
              const SizedBox(height: 15),
              
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: "일정 이름 : ",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    selectedTime == null ? "약속 시간: 미정" : "약속 시간: ${selectedTime!.format(context)}",
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.indigo),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade400),
                    onPressed: () async {
                      final TimeOfDay? time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (time != null) {
                        setDialogState(() {
                          selectedTime = time;
                        });
                      }
                    },
                    icon: const Icon(Icons.access_time, size: 18),
                    label: const Text("시간 설정"),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          _dialogIsMonthlyRepeat = !_dialogIsMonthlyRepeat;
                        });
                      },
                      child: Row(
                        children: [
                          Checkbox(
                            value: _dialogIsMonthlyRepeat,
                            onChanged: (bool? value) {
                              setDialogState(() {
                                _dialogIsMonthlyRepeat = value ?? false;
                              });
                            },
                          ),
                          const Text("매달 반복", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          _dialogIsPinned = !_dialogIsPinned;
                        });
                      },
                      child: Row(
                        children: [
                          Checkbox(
                            value: _dialogIsPinned,
                            activeColor: Colors.orange,
                            onChanged: (bool? value) {
                              setDialogState(() {
                                _dialogIsPinned = value ?? false;
                              });
                            },
                          ),
                          const Text("상단 고정📌", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              const Text("일정 이미지 선택", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),
              SizedBox(
                height: 70,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = selectedImageUrl == cat["url"];
                    return GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          selectedImageUrl = cat["url"]!;
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.indigo.shade50 : Colors.transparent,
                          border: Border.all(
                            color: isSelected ? Colors.indigo : Colors.grey.shade300,
                            width: isSelected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildCategoryContainer(cat["url"]!, 30, 30),
                            const SizedBox(height: 4),
                            Text(cat["name"]!, style: const TextStyle(fontSize: 10)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                width: double.infinity,
                height: 45,
                margin: const EdgeInsets.only(top: 20, bottom: 20),
                child: ElevatedButton(
                  onPressed: () {
                    if (titleController.text.isNotEmpty) {
                      setState(() {
                        _myDDayList.add({
                          "id": DateTime.now().toString(),
                          "title": titleController.text,
                          "date": chosenDate,
                          "imageUrl": selectedImageUrl,
                          "time": selectedTime != null ? selectedTime!.format(context) : "시간 미정",
                          "isMonthlyRepeat": _dialogIsMonthlyRepeat,
                          "isPinned": _dialogIsPinned,
                        });
                      });
                      Navigator.pop(context);
                    }
                  },
                  child: const Text("디데이 등록하기"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 2. [수정 및 삭제] 통합 팝업 창
  void _showEditDeleteDialog(Map<String, dynamic> item, int originalIndex) {
    TextEditingController titleController = TextEditingController(text: item['title']);
    String selectedImageUrl = item['imageUrl'];
    DateTime currentDate = item['date'];
    String currentTimeString = item['time'] ?? "시간 미정";
    
    _dialogIsMonthlyRepeat = item['isMonthlyRepeat'] ?? false;
    _dialogIsPinned = item['isPinned'] ?? false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 20, right: 20, top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("일정 수정 및 삭제", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.indigo)),
                  // 🌟 [오류 수정 완료] 휴지통 아이콘을 눌렀을 때 팝업 바텀시트가 먼저 꺼지고, 메인 상태가 확실하게 리프레시되도록 Navigator 위치를 안전하게 조정했습니다.
                  IconButton(
                    icon: const Icon(Icons.delete_forever, color: Colors.red, size: 28),
                    onPressed: () {
                      Navigator.pop(context); // 1. 팝업창을 먼저 안전하게 완전히 닫아줌
                      setState(() {
                        // 2. 고유 ID 식별자를 매칭하여 메인 데이터베이스 리스트에서 영구 소멸시킴
                        _myDDayList.removeWhere((element) => element['id'] == item['id']);
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 15),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: "일정 이름 수정",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("약속 시간: $currentTimeString", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.indigo)),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade400),
                    onPressed: () async {
                      final TimeOfDay? time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.now(),
                      );
                      if (time != null) {
                        setDialogState(() {
                          currentTimeString = time.format(context);
                        });
                      }
                    },
                    icon: const Icon(Icons.access_time, size: 18),
                    label: const Text("시간 변경"),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          _dialogIsMonthlyRepeat = !_dialogIsMonthlyRepeat;
                        });
                      },
                      child: Row(
                        children: [
                          Checkbox(
                            value: _dialogIsMonthlyRepeat,
                            onChanged: (bool? value) {
                              setDialogState(() {
                                _dialogIsMonthlyRepeat = value ?? false;
                              });
                            },
                          ),
                          const Text("매달 반복", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          _dialogIsPinned = !_dialogIsPinned;
                        });
                      },
                      child: Row(
                        children: [
                          Checkbox(
                            value: _dialogIsPinned,
                            activeColor: Colors.orange,
                            onChanged: (bool? value) {
                              setDialogState(() {
                                _dialogIsPinned = value ?? false;
                              });
                            },
                          ),
                          const Text("상단 고정📌", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              const Text("일정 이미지 변경", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),
              SizedBox(
                height: 70,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final cat = _categories[index];
                    final isSelected = selectedImageUrl == cat["url"];
                    return GestureDetector(
                      onTap: () {
                        setDialogState(() {
                          selectedImageUrl = cat["url"]!;
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.indigo.shade50 : Colors.transparent,
                          border: Border.all(
                            color: isSelected ? Colors.indigo : Colors.grey.shade300,
                            width: isSelected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildCategoryContainer(cat["url"]!, 30, 30),
                            const SizedBox(height: 4),
                            Text(cat["name"]!, style: const TextStyle(fontSize: 10)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                width: double.infinity,
                height: 45,
                margin: const EdgeInsets.only(top: 20, bottom: 20),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
                  onPressed: () {
                    if (titleController.text.isNotEmpty) {
                      setState(() {
                        final targetIdx = _myDDayList.indexWhere((element) => element['id'] == item['id']);
                        _myDDayList[targetIdx] = {
                          "id": item['id'],
                          "title": titleController.text,
                          "date": currentDate,
                          "imageUrl": selectedImageUrl,
                          "time": currentTimeString,
                          "isMonthlyRepeat": _dialogIsMonthlyRepeat,
                          "isPinned": _dialogIsPinned,
                        };
                      });
                      Navigator.pop(context);
                    }
                  },
                  child: const Text("수정 완료"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedList = _getSortedList();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text("D-Day 기념일 달력"),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.indigo,
      ),
      body: Column(
        children: [
          // 1. 상단 달력 UI
          Container(
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, spreadRadius: 2),
              ],
            ),
            child: TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2035, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: _calendarFormat,
              selectedDayPredicate: (day) {
                return isSameDay(_selectedDay, day);
              },
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
                _showAddDialog(selectedDay);
              },
              onFormatChanged: (format) {
                setState(() {
                  _calendarFormat = format;
                });
              },
              onPageChanged: (focusedDay) {
                _focusedDay = focusedDay;
              },
              eventLoader: _getEventsForDay,
              
              calendarStyle: const CalendarStyle(
                isTodayHighlighted: true,
                selectedTextStyle: TextStyle(color: Colors.white),
                markerDecoration: BoxDecoration(
                  color: Colors.indigoAccent,
                  shape: BoxShape.circle,
                ),
              ),
              headerStyle: HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
                titleTextStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                titleTextFormatter: (date, locale) => DateFormat('yyyy년 M월').format(date),
              ),
            ),
          ),

          // 중앙 타이틀 바
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: const [
                Icon(Icons.list_alt, color: Colors.indigo),
                SizedBox(width: 8),
                Text("내가 등록한 디데이 목록", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
          ),

          // 2. 하단 리스트 영역
          Expanded(
            child: sortedList.isEmpty
                ? const Center(
                    child: Text(
                      "달력에서 날짜를 선택해\n나만의 일정을 등록해 보세요!",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 15),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: sortedList.length,
                    itemBuilder: (context, index) {
                      final item = sortedList[index];
                      final isRepeat = item['isMonthlyRepeat'] ?? false;
                      final isPinned = item['isPinned'] ?? false;
                      final dDay = _calculateDDay(item['date'], isRepeat);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: isPinned 
                              ? const BorderSide(color: Colors.orangeAccent, width: 1.5) 
                              : BorderSide.none,
                        ),
                        elevation: isPinned ? 3 : 1,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: _buildCategoryContainer(
                              item['imageUrl'] ?? _categories[0]["url"]!,
                              40,
                              40,
                            ),
                          ),
                          title: Row(
                            children: [
                              if (isPinned) const Icon(Icons.star, color: Colors.orangeAccent, size: 18),
                              if (isPinned) const SizedBox(width: 4),
                              Text(
                                isRepeat ? "[매달] ${item['title']}" : item['title'],
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            isRepeat 
                                ? "매월 ${item['date'].day}일  |  ${item['time']}"
                                : "${item['date'].year}.${item['date'].month}.${item['date'].day}  |  ${item['time']}",
                            style: const TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: dDay >= 0 ? Colors.red.shade50 : Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              dDay == 0 ? "D-Day" : (dDay > 0 ? "D-$dDay" : "D+${dDay.abs()}"),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: dDay >= 0 ? Colors.red.shade700 : Colors.blue.shade700,
                              ),
                            ),
                          ),
                          onTap: () {
                            _showEditDeleteDialog(item, index);
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}