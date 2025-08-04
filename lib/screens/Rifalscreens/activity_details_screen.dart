import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'group_chat_screen.dart';

class ActivityDetailsScreen extends StatefulWidget {
  final String activityId;
  const ActivityDetailsScreen({super.key, required this.activityId});

  @override
  State<ActivityDetailsScreen> createState() => _ActivityDetailsScreenState();
}

class _ActivityDetailsScreenState extends State<ActivityDetailsScreen> {
  bool liked = false;
  bool joined = false;
  int totalLikes = 0;
  int totalJoined = 0;
  bool full = false;
  Map<String, dynamic>? activityData;
  Map<String, dynamic>? creatorData;
  bool loading = true;

  String userId = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    getActivity();
  }

  Future<void> getActivity() async {
    final doc = await FirebaseFirestore.instance
        .collection('activities')
        .doc(widget.activityId)
        .get();

    if (doc.exists) {
      final data = doc.data()!;
      final creator = await FirebaseFirestore.instance
          .collection('users')
          .doc(data['creatorId'])
          .get();

      var likesDoc = await FirebaseFirestore.instance
          .collection('activities')
          .doc(widget.activityId)
          .collection('likes')
          .doc(userId)
          .get();

      var joinedDoc = await FirebaseFirestore.instance
          .collection('activities')
          .doc(widget.activityId)
          .collection('joinedUsers')
          .doc(userId)
          .get();

      var allJoined = await FirebaseFirestore.instance
          .collection('activities')
          .doc(widget.activityId)
          .collection('joinedUsers')
          .get();

      var maxCount = data['count'] ?? 0;
setState(() {
  liked = likesDoc.exists;
  joined = joinedDoc.exists;
  totalLikes = data['likes'] ?? 0;
  totalJoined = allJoined.docs.length;
full = maxCount > 0 && totalJoined >= maxCount;
  activityData = data;
  creatorData = creator.data();
  loading = false;
});
    }}

  void showJoinedUsersDialog() async {
    final joinedUsersSnapshot = await FirebaseFirestore.instance
        .collection('activities')
        .doc(widget.activityId)
        .collection('joinedUsers')
        .get();

    List<String> userIds = joinedUsersSnapshot.docs.map((doc) => doc.id).toList();

    if (userIds.isEmpty) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FutureBuilder(
        future: FirebaseFirestore.instance
            .collection('users')
            .where(FieldPath.documentId, whereIn: userIds)
            .get(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final users = snapshot.data!.docs;

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('المنضمون للنشاط', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                ...users.map((userDoc) {
                  final user = userDoc.data();
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: user['photoUrl'] != null
                          ? NetworkImage(user['photoUrl'])
                          : const AssetImage('assets/images/profile.png') as ImageProvider,
                    ),
                    title: Text(user['name'] ?? 'بدون اسم'),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }

  void Like() async {
    final likeRef = FirebaseFirestore.instance
        .collection('activities')
        .doc(widget.activityId)
        .collection('likes')
        .doc(userId);

    if (liked) {
      await likeRef.delete();//تراجع اليوزر عن اللايك
      await FirebaseFirestore.instance
          .collection('activities')
          .doc(widget.activityId)
          .update({'likes': FieldValue.increment(-1)});
      setState(() {
        liked = false;
        totalLikes -= 1;
      });
    } else {
      await likeRef.set({'likedAt': Timestamp.now()});
      await FirebaseFirestore.instance
          .collection('activities')
          .doc(widget.activityId)
          .update({'likes': FieldValue.increment(1)});
      setState(() {
        liked = true;
        totalLikes += 1;
      });
    }
  }

  void Join() async {
    if (joined || full) return;

    final joinRef = FirebaseFirestore.instance
        .collection('activities')
        .doc(widget.activityId)
        .collection('joinedUsers')
        .doc(userId);

    await joinRef.set({'joinedAt': Timestamp.now()});

    setState(() {
      joined = true;
      totalJoined += 1;
      if (activityData != null && totalJoined >= (activityData!['count'] ?? 0)) {
        full = true;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم الانضمام للنشاط')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تفاصيل النشاط'),
          backgroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.amber),
          centerTitle: true,
        ),
        backgroundColor: const Color(0xFFFBF8F0),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(16.0),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (activityData!['imageBytes'] != null)
                        Container(
                          height: 200,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            image: DecorationImage(
                              image: MemoryImage(activityData!['imageBytes'].bytes),
                              fit: BoxFit.cover,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      const SizedBox(height: 16),
                      if (creatorData != null)
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundImage: creatorData!['photoUrl'] != null
                                  ? NetworkImage(creatorData!['photoUrl'])
                                  : const AssetImage('assets/images/profile.png') as ImageProvider,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              creatorData!['name'] ?? 'مستخدم',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      const SizedBox(height: 16),
                      Text(
                        activityData!['name'],
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        activityData!['type'] ?? '',
                        style: const TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        activityData!['description'],
                        style: const TextStyle(fontSize: 18),
                      ),
                      if ((activityData!['requirements'] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'المتطلبات:',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          activityData!['requirements'],
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Icon(Icons.access_time),
                          const SizedBox(width: 8),
                          Text((activityData!['time'] as Timestamp).toDate().toString()),
                          const Spacer(),
                          const Icon(Icons.location_on),
                          const SizedBox(width: 8),
                          Text(activityData!['location'] ?? ''),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(Icons.person),
                          const SizedBox(width: 8),
                          Text(activityData!['organizer'] ?? ''),
                          const Spacer(),
                          const Icon(Icons.phone),
                          const SizedBox(width: 8),
                          Text(activityData!['contactInfo'] ?? ''),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: Icon(
                              liked ? Icons.thumb_up : Icons.thumb_up_alt_outlined,
                              color: liked ? Colors.amber : Colors.grey,
                            ),
                            onPressed: Like,
                          ),
                          GestureDetector(
                            onTap: showJoinedUsersDialog,
                            child: Column(
                              children: [
                                const Icon(Icons.people),
                                Text('$totalJoined مشارك', style: const TextStyle(decoration: TextDecoration.underline, color: Color.fromARGB(255, 0, 0, 0))),
                              ],
                            ),
                          ),
                          joined || userId == activityData!['creatorId']
                              ? ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => GroupChatScreen(
                                          activityId: widget.activityId,
                                        ),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber,
                                  ),
                                  child: const Text('الدردشة', style: TextStyle(color: Colors.white, fontSize: 18)),
                                )
                              : ElevatedButton(
                                  onPressed: full || joined ? null : Join,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber,
                                  ),
                                  child: Text(joined
                                      ? 'تم الانضمام'
                                      : full
                                          ? 'مكتمل'
                                          : 'انضمام'),
                                ),
                        ],
                      )
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}