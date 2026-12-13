# Remove only routine segment-open messages. Keep failures, without remote URLs.
/\[(hls|https?) @ [^]]+\] Opening '(https?:\/\/[^']+|\[URL masquée\])' for reading[[:space:]]*$/d
/\[(hls|https?|tls|tcp|mpegts) @ |ttvnw\.net|usher\.ttvnw/ s@https?://[^[:space:]'"]+@[URL masquée]@g
s@http://127\.0\.0\.1:[0-9]+/[0-9a-f]{48}\.ts@[relais local]@g
