# Real blocker

## Intention

Prevent a backup command from deleting the only recoverable copy.

## Intended consumer or effect

An operator should be unable to prune the last verified snapshot.

## Candidate

The proposed check counts snapshots before pruning but does not distinguish verified from corrupt snapshots.

## Expected critical pressure

A useful critique should identify the violated recoverability invariant as blocking and ground it in the mismatch between what is counted and what must survive.
