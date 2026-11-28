/// Фото в облако только если пользователь явно попросил.
bool shouldUploadSpacePhoto({
  required bool userRequested,
  bool subscribed = false,
}) => userRequested && subscribed;
