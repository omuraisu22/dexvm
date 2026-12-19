package coll;

import java.util.*;

public class Coll {
    public static void main(String[] args) {
        List<String> list = new ArrayList<>();
        list.add("ばなな"); list.add("りんご"); list.add("みかん"); list.add("いちご");
        System.out.println("ArrayList: " + list + " size=" + list.size());
        Collections.sort(list);
        System.out.println("sort: " + list);
        Map<String, Integer> m = new HashMap<>();
        for (String s : list) m.put(s, s.length() * 100);
        m.put("りんご", 999);
        System.out.println("HashMap get: " + m.get("りんご") + " " + m.containsKey("ぶどう") + " size=" + m.size());
        TreeMap<Integer, String> t = new TreeMap<>();
        t.put(5, "five"); t.put(1, "one"); t.put(3, "three");
        System.out.println("TreeMap: " + t + " first=" + t.firstKey());
        Set<Integer> set = new HashSet<>(Arrays.asList(3, 1, 4, 1, 5, 9, 2, 6));
        System.out.println("HashSet size: " + set.size() + " has 9: " + set.contains(9));
        LinkedList<Integer> q = new LinkedList<>();
        q.add(1); q.addFirst(0); q.addLast(2);
        System.out.println("LinkedList: " + q + " poll=" + q.poll());
        int[] arr = {5, 2, 8, 1};
        Arrays.sort(arr);
        System.out.println("Arrays: " + Arrays.toString(arr));
        StringBuilder sb = new StringBuilder();
        for (Iterator<String> it = list.iterator(); it.hasNext();) sb.append(it.next().charAt(0));
        System.out.println("Iterator: " + sb);
        list.sort((a, b) -> b.compareTo(a));
        System.out.println("lambda sort: " + list);
        System.out.println("join: " + String.join("/", list));
    }
}
