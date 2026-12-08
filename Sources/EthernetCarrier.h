#include <sys/types.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/sockio.h>
#include <net/if.h>
#include <net/if_media.h>
#include <string.h>
#include <unistd.h>

// Read the driver's carrier flag. The socket is used only for the local ioctl.
static inline int readEthernetCarrier(const char *name) {
    struct ifmediareq media = {0};
    if (strlcpy(media.ifm_name, name, sizeof media.ifm_name) >= sizeof media.ifm_name) {
        return -1;
    }
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) {
        return -1;
    }
    int result = ioctl(fd, SIOCGIFMEDIA, &media);
    close(fd);
    if (result < 0 || !(media.ifm_status & IFM_AVALID)) {
        return -1;
    }
    return (media.ifm_status & IFM_ACTIVE) != 0;
}
