// A Free account's playlists are not played as they are: Spotify's player adds tracks of its own to them
// (the mobile free tier's injected and filler tracks, and Smart Shuffle's recommendations switched on for
// the account), and Spoof Premium does not always keep them out: playback left the playlist for songs by
// artists near it and came back only after several skips (device, 2026-12-06). A track that says it was
// added is passed over for the next one of the playlist itself as soon as it comes up.
//
// What marks one, as strings of Spotify 9.1.94's binary: the metadata keys mft.injection_source,
// mft.injection_reason and mft.externally_injected the player core writes on a track it injects,
// is_recommendation on Smart Shuffle's, and the provider enhanced_recommendation. Radio and autoplay are
// other providers and are left alone, as is whatever was queued by hand.
#import "Core/SGCore.h"
#import "AdBlock.h"
#import "Shared/Player/PlayerState.h"

static const NSUInteger kMostInARow = 12;

static NSString *providerOf(SPTPlayerTrack *track) {
    NSString *provider = [track respondsToSelector:@selector(provider)] ? track.provider : nil;
    return [provider isKindOfClass:NSString.class] ? provider : @"";
}

static NSDictionary *metadataOf(SPTPlayerTrack *track) {
    NSDictionary *metadata = [track respondsToSelector:@selector(metadata)] ? track.metadata : nil;
    return [metadata isKindOfClass:NSDictionary.class] ? metadata : @{};
}

// Why `track` is one Spotify added, nil for a track of the playlist, the queue, a radio or autoplay.
static NSString *addedReason(id track) {
    if (![track isKindOfClass:NSClassFromString(@"SPTPlayerTrack")]) return nil;
    NSString *provider = providerOf(track);
    if ([provider isEqualToString:@"queue"]) return nil;
    NSDictionary *metadata = metadataOf(track);
    for (NSString *key in @[@"mft.injection_source", @"mft.injection_reason"]) {
        NSString *value = [metadata[key] description];
        if (value.length) return [NSString stringWithFormat:@"%@ %@", key, value];
    }
    for (NSString *key in @[@"mft.externally_injected", @"is_recommendation"]) {
        if ([[metadata[key] description] isEqualToString:@"true"]) return key;
    }
    if ([provider isEqualToString:@"enhanced_recommendation"]) return @"provider enhanced_recommendation";
    return nil;
}

@interface SGAddedTrackSkipper : NSObject <SGPlayerStateObserver>
@end

@implementation SGAddedTrackSkipper {
    NSString *_last;        // the track last looked at
    NSUInteger _inARow;
    NSMutableSet<NSString *> *_providersSaid;
}

- (void)playerStateDidChange:(SPTPlayerState *)state {
    SPTPlayerTrack *track = state.track;
    NSString *uri = SGURIString(track.URI);
    if (!uri || [uri isEqualToString:_last]) return;
    _last = uri;

    // Once a provider: what plays that is neither the playlist's nor the queue's, for the log to name it.
    NSString *provider = providerOf(track);
    if (!_providersSaid) _providersSaid = [NSMutableSet set];
    if (provider.length && ![provider isEqualToString:@"context"] && ![provider isEqualToString:@"queue"] && ![_providersSaid containsObject:provider]) {
        [_providersSaid addObject:provider];
        NSMutableArray<NSString *> *keys = [NSMutableArray array];
        for (NSString *key in metadataOf(track)) {
            if ([key hasPrefix:@"mft."] || [key hasPrefix:@"shuffle."] || [key containsString:@"recommend"] || [key containsString:@"autoplay"]) [keys addObject:key];
        }
        SGLog(@"added tracks: %@ comes from provider %@ (%@), context %@", track.trackTitle, provider,
              keys.count ? [keys componentsJoinedByString:@", "] : @"no telling metadata", SGURIString(state.contextURI) ?: @"none");
    }

    // Only in a playlist, the library or an album: a radio's tracks are all recommendations.
    NSString *context = SGURIString(state.contextURI) ?: @"";
    BOOL listed = [context containsString:@":playlist:"] || [context containsString:@":collection"] || [context containsString:@":album:"];
    NSString *reason = listed && ![provider isEqualToString:@"autoplay"] ? addedReason(track) : nil;
    if (!reason) {
        _inARow = 0;
        return;
    }
    if (!SGFlag(SGKeyFakePremium, YES) || !SGFlag(SGKeySkipAddedTracks, YES)) return;
    if (++_inARow > kMostInARow) {
        if (_inARow == kMostInARow + 1) SGLog(@"added tracks: %lu in a row, left to play", (unsigned long)kMostInARow);
        return;
    }
    // On to the next track that is the playlist's own, in one step where the player can.
    id<SPTPlayer> player = SGPlaybackPlayer();
    SPTPlayerTrack *next = nil;
    id future = [state respondsToSelector:@selector(future)] ? state.future : nil;
    for (id each in [future isKindOfClass:NSArray.class] ? future : @[]) {
        if ([each isKindOfClass:NSClassFromString(@"SPTPlayerTrack")] && !addedReason(each)) { next = each; break; }
    }
    NSString *title = track.trackTitle;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (next && [player respondsToSelector:@selector(skipToNextTrackWithOptions:track:)]) [player skipToNextTrackWithOptions:nil track:next];
        else if ([player respondsToSelector:@selector(skipToNextTrack)]) [player skipToNextTrack];
        else return;
        SGLog(@"added tracks: %@ was added by Spotify (%@), skipped to %@", title, reason, next ? next.trackTitle : @"the next track");
    });
}

@end

__attribute__((constructor)) static void SGAddedTracksInstall(void) {
    static SGAddedTrackSkipper *skipper;
    skipper = [SGAddedTrackSkipper new];
    dispatch_async(dispatch_get_main_queue(), ^{ SGAddPlayerStateObserver(skipper); });
}
