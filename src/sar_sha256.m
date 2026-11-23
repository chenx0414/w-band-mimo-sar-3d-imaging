function hash = sar_sha256(file)
fid = fopen(file,'rb');
assert(fid >= 0,'Cannot read %s',file);
guard = onCleanup(@() fclose(fid));
digest = java.security.MessageDigest.getInstance('SHA-256');
while ~feof(fid)
    digest.update(fread(fid,8*1024*1024,'*uint8'));
end
hash = lower(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[]));
end
