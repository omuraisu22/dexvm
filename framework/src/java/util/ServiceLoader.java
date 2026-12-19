package java.util;

import java.util.function.Consumer;
import java.util.function.Supplier;
import java.util.stream.Stream;
import java.util.stream.StreamSupport;

/** DexVM: META-INF/services/名前 を APK から読んで、書いてあるクラスを作る */
public final class ServiceLoader<S> implements Iterable<S> {
    public interface Provider<S> extends Supplier<S> {
        Class<? extends S> type();
        S get();
    }

    private final Class<S> service;
    private final List<String> names = new ArrayList<>();
    private final List<S> made = new ArrayList<>();

    private ServiceLoader(Class<S> svc) {
        service = Objects.requireNonNull(svc);
        reload();
    }

    public void reload() {
        names.clear(); made.clear();
        byte[] b = dexvm.Host.apkFile("META-INF/services/" + service.getName());
        if (b == null) return;
        for (String line : new String(b, java.nio.charset.StandardCharsets.UTF_8).split("\n")) {
            int h = line.indexOf('#');
            if (h >= 0) line = line.substring(0, h);
            line = line.trim();
            if (!line.isEmpty() && !names.contains(line)) names.add(line);
        }
    }

    @SuppressWarnings("unchecked")
    private S make(int i) {
        while (made.size() <= i) made.add(null);
        S s = made.get(i);
        if (s == null) {
            try {
                Class<?> c = Class.forName(names.get(i));
                s = service.cast(c.getDeclaredConstructor().newInstance());
            } catch (Throwable t) {
                throw new ServiceConfigurationError(service.getName() + ": " + names.get(i), t);
            }
            made.set(i, s);
        }
        return s;
    }

    public Iterator<S> iterator() {
        return new Iterator<S>() {
            int i = 0;
            public boolean hasNext() { return i < names.size(); }
            public S next() { if (i >= names.size()) throw new NoSuchElementException(); return make(i++); }
        };
    }

    public Optional<S> findFirst() { return names.isEmpty() ? Optional.empty() : Optional.of(make(0)); }

    public Stream<Provider<S>> stream() {
        List<Provider<S>> ps = new ArrayList<>();
        for (int i = 0; i < names.size(); i++) {
            final int k = i;
            ps.add(new Provider<S>() {
                @SuppressWarnings("unchecked")
                public Class<? extends S> type() {
                    try { return (Class<? extends S>) Class.forName(names.get(k)); } catch (ClassNotFoundException e) { throw new ServiceConfigurationError(names.get(k), e); }
                }
                public S get() { return make(k); }
            });
        }
        return ps.stream();
    }

    public static <S> ServiceLoader<S> load(Class<S> service, ClassLoader loader) { return new ServiceLoader<>(service); }
    public static <S> ServiceLoader<S> load(Class<S> service) { return new ServiceLoader<>(service); }
    public static <S> ServiceLoader<S> loadInstalled(Class<S> service) { return new ServiceLoader<>(service); }
    public static <S> S loadFromSystemProperty(Class<S> service) { return null; }

    public String toString() { return "java.util.ServiceLoader[" + service.getName() + "]"; }
}
